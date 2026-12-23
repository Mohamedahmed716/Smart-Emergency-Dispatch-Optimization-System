-- gen_bulk_data.sql - TIMING-ONLY bulk rows for the indexing experiment.
--
-- *** NEVER run this against a tier database. ***
-- Run it only into a throwaway database (e.g. dispatch_bench) whose schema
-- came from backend/src/main/resources/db/01_tables.sql (+ 02_views.sql).
-- Password hashes below are dummies: these rows exist so EXPLAIN ANALYZE has
-- realistic selectivity, and must never be presented as real accounts.
--
-- Sizes: 4,100 users / 4,000 operators / 100,000 incidents / 60,000 assignments.
-- Deterministic (no RAND()): the same script rebuilds the same bench data.
-- MySQL syntax note: WITH RECURSIVE follows INSERT INTO ... (cols).
SET SESSION cte_max_recursion_depth = 200000;

-- users: 1..4000 operators, 4001..4100 citizens
INSERT INTO users (user_id, full_name, email, password_hash, role, created_at)
WITH RECURSIVE seq(n) AS (
    SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 4100
)
SELECT n,
       CASE WHEN n <= 4000 THEN CONCAT('Bench Operator ', n)
            ELSE CONCAT('Bench Citizen ', n - 4000) END,

       CASE WHEN n <= 4000 THEN CONCAT('bench_op_', n, '@bench.local')
            ELSE CONCAT('bench_cit_', n - 4000, '@bench.local') END,

       'bench-only-not-a-login',
       CASE WHEN n <= 4000 THEN 'operator' ELSE 'citizen' END,
       NOW() - INTERVAL n HOUR
FROM seq;

-- operators: 1..2000 on_mission (have the active assignments), 2001..3000
-- available (nearest-operator candidates), 3001..4000 off_duty
INSERT INTO operators (operator_id, badge_code, duty_status, current_lat, current_lng)
WITH RECURSIVE seq(n) AS (
    SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 4000
)
SELECT n,
       CONCAT('BENCH-', n),
       CASE WHEN n <= 2000 THEN 'on_mission'
            WHEN n <= 3000 THEN 'available' ELSE 'off_duty' END,
       31.20 + ((n * 7919) % 1800) / 100000.0,
       29.90 + ((n * 104729) % 2100) / 100000.0
FROM seq;

-- incidents: 100,000 spread over the last ~28 h
INSERT INTO incidents (incident_id, citizen_id, description, severity, lat, lng, reported_at)
WITH RECURSIVE seq(n) AS (
    SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 100000
)
SELECT n,
       4001 + ((n - 1) % 100),
       CONCAT('bench incident ', n),
       1 + ((n * 7) % 5),
       31.20 + ((n * 7919) % 1800) / 100000.0,
       29.90 + ((n * 104729) % 2100) / 100000.0,
       NOW() - INTERVAL ((n * 13) % 100000) SECOND
FROM seq;

-- assignments: incidents 1..2000 active on operators 1..2000 (respects the
-- one-active-per-operator / per-incident unique indexes); 2001..60000 resolved.
INSERT INTO assignments (incident_id, operator_id, assigned_at, arrived_at, resolved_at)
SELECT i.incident_id,
       CASE WHEN i.incident_id <= 2000 THEN i.incident_id
            ELSE 1 + ((i.incident_id * 31) % 2000) END,

       i.reported_at + INTERVAL 60 SECOND,

       CASE WHEN i.incident_id <= 2000 THEN NULL
            ELSE i.reported_at + INTERVAL 180 SECOND END,
            
       CASE WHEN i.incident_id <= 2000 THEN NULL
            ELSE i.reported_at + INTERVAL 780 SECOND END
FROM incidents i
WHERE i.incident_id <= 60000;
