# Indexing experiment

Measured 2026-12-23 on a throwaway `dispatch_bench` database (created,
measured, dropped; tier DB untouched). The index below is **proposed to the
backend owner**, not applied to the shared schema here.

Bench data (`proofs/tools/gen_bulk_data.sql`, deterministic): 4,100 users ·
4,000 operators · 100,000 incidents · 60,000 assignments (2,000 active).

## Picked

```sql
CREATE INDEX idx_assignments_resolved_op_inc
    ON assignments(resolved_at, operator_id, incident_id);
```

For the active-assignment checks (`WHERE resolved_at IS NULL GROUP BY
operator_id/incident_id HAVING COUNT(*) > 1`, as in `verify.py`):

| Query | Before (×3) | After (×3) |
|---|---|---|
| by operator | 67.1 / 63.1 / 63.2 ms | **1.55 / 1.73 / 1.22 ms (~40×)** |
| by incident | 57.1 / 54.8 / 52.4 ms | **3.42 / 1.56 / 3.29 ms (~20×)** |

Why it wins: `resolved_at` first turns "active rows" into an index range
lookup (2,000 rows here instead of scanning all 60,000); the trailing
columns make both group-bys covering (no table lookups). Cost grows with
*active* rows, not with total history. The other hot queries (priority
pick, nearest operator, per-hour aggregation) were unchanged.

## Not picked

`assignments(operator_id, resolved_at)` — improved by-operator to
18.4/13.9/11.0 ms, but it still scans all 60,000 index entries and filters
`resolved_at IS NULL` per group. The picked index range-scans only the
active rows, so it dominates as history grows.

## Reproduce

```bash
mysql -e "CREATE DATABASE dispatch_bench"
mysql dispatch_bench < backend/src/main/resources/db/01_tables.sql
mysql dispatch_bench < backend/src/main/resources/db/02_views.sql
mysql dispatch_bench < proofs/tools/gen_bulk_data.sql
# EXPLAIN ANALYZE active-assignment queries -- before (table above)
mysql dispatch_bench -e "CREATE INDEX idx_assignments_resolved_op_inc ON assignments(resolved_at, operator_id, incident_id)"
# EXPLAIN ANALYZE again -- after
mysql -e "DROP DATABASE dispatch_bench"
```
