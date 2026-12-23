-- =====================================================================
-- Reporting views. Executed on every app boot by DatabaseInitializer
-- (the initializer splits on semicolons), so every statement here must stay valid.
-- Consumers: StatsRepository -> /api/stats -> admin panel (Member 2),
-- and Member 5 proof scripts (verify / results) reading by SQL.
-- =====================================================================

-- ---------------------------------------------------------------------
-- v_response_time_stats
--   Grain : exactly ONE row, always (COALESCE gives 0.0 on empty data).
--   Rows  : assignments that have arrived (arrived_at IS NOT NULL),
--           joined to their incident.
--   Cols  : avg/min/max of (arrived_at - reported_at) in SECONDS.
--   Caveat: unarrived/resolved-never assignments are excluded, so this
--           is response time for missions that reached the scene.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_response_time_stats AS
SELECT
    COALESCE(AVG(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS avg_response_seconds,
    COALESCE(MIN(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS min_response_seconds,
    COALESCE(MAX(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS max_response_seconds
FROM assignments a
JOIN incidents i ON i.incident_id = a.incident_id
WHERE a.arrived_at IS NOT NULL;

-- ---------------------------------------------------------------------
-- v_unit_utilization
--   Grain : exactly ONE row, always (0 counts on empty data).
--   Rows  : CURRENT snapshot of the operators table - counts by
--           duty_status right now. It is NOT a time ratio: no duty
--           intervals are recorded anywhere in the schema.
--   Cols  : on_duty (available+on_mission), busy (on_mission),
--           available, off_duty, utilization_rate = busy / on_duty
--           at this instant (0.0 when nobody is on duty).
--   Caveat: locked contract for StatsRepository + admin panel.
--           Do not rename/reshape these columns (see D6 in
--           docs/designs/member5-database-data-proof.md).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_unit_utilization AS
SELECT
    COALESCE(SUM(CASE WHEN duty_status IN ('available', 'on_mission') THEN 1 ELSE 0 END), 0) AS on_duty,
    COALESCE(SUM(CASE WHEN duty_status = 'on_mission' THEN 1 ELSE 0 END), 0) AS busy,
    COALESCE(SUM(CASE WHEN duty_status = 'available' THEN 1 ELSE 0 END), 0) AS available,
    COALESCE(SUM(CASE WHEN duty_status = 'off_duty' THEN 1 ELSE 0 END), 0) AS off_duty,
    CASE
        WHEN COALESCE(SUM(CASE WHEN duty_status IN ('available', 'on_mission') THEN 1 ELSE 0 END), 0) = 0 THEN 0.0
        ELSE ROUND(
            SUM(CASE WHEN duty_status = 'on_mission' THEN 1 ELSE 0 END) * 1.0
            / SUM(CASE WHEN duty_status IN ('available', 'on_mission') THEN 1 ELSE 0 END),
            4
        )
    END AS utilization_rate
FROM operators;

-- ---------------------------------------------------------------------
-- v_incident_status_counts
--   Grain : exactly ONE row, always.
--   Rows  : every incident, classified by DERIVED status:
--             1. active assignment exists -> its generated status
--                ('assigned' or 'arrived')
--             2. else any assignment exists -> 'resolved'
--             3. else -> 'pending'
--           There is no status column on incidents, and this derivation
--           is the single source for the counts.
--   Cols  : pending, assigned, arrived, resolved (counts).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_incident_status_counts AS
SELECT
    COALESCE(SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END), 0) AS pending,
    COALESCE(SUM(CASE WHEN status = 'assigned' THEN 1 ELSE 0 END), 0) AS assigned,
    COALESCE(SUM(CASE WHEN status = 'arrived' THEN 1 ELSE 0 END), 0) AS arrived,
    COALESCE(SUM(CASE WHEN status = 'resolved' THEN 1 ELSE 0 END), 0) AS resolved
FROM (
    SELECT
        CASE
            WHEN act.assignment_id IS NOT NULL THEN act.status
            WHEN EXISTS (SELECT 1 FROM assignments r WHERE r.incident_id = i.incident_id) THEN 'resolved'
            ELSE 'pending'
        END AS status
    FROM incidents i
    LEFT JOIN assignments act
           ON act.incident_id = i.incident_id
          AND act.resolved_at IS NULL
) derived;

-- ---------------------------------------------------------------------
-- v_incidents_per_hour
--   Grain : ONE ROW PER HOUR BUCKET that has >= 1 incident
--           (hours with no incidents produce no row).
--   Cols  : hour_bucket text 'YYYY-MM-DDTHH:00:00Z' (UTC-truncated
--           reported_at), incident_count.
--   Note  : StatsRepository filters this by parsing hour_bucket back
--           with STR_TO_DATE and comparing to NOW()-INTERVAL hours,
--           so the text format must not change.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_incidents_per_hour AS
SELECT
    DATE_FORMAT(reported_at, '%Y-%m-%dT%H:00:00Z') AS hour_bucket,
    COUNT(*) AS incident_count
FROM incidents
GROUP BY DATE_FORMAT(reported_at, '%Y-%m-%dT%H:00:00Z');

-- ---------------------------------------------------------------------
-- v_double_assignment_check
--   Grain : exactly ONE row.
--   Cols  : double_assigned_operators = number of operators with
--           >1 active assignment, double_assigned_incidents = number
--           of incidents with >1 active assignment. Active = the
--           generated status IN ('assigned','arrived').
--   Use   : fast cross-check only (counts, not identities). Member 5's
--           verify.py runs the direct queries to print offending rows.
--           Both counts must be 0 after every tier run.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_double_assignment_check AS
SELECT
    (SELECT COUNT(*) FROM (
        SELECT operator_id
        FROM assignments
        WHERE status IN ('assigned', 'arrived')
        GROUP BY operator_id
        HAVING COUNT(*) > 1
    ) dup_ops) AS double_assigned_operators,
    (SELECT COUNT(*) FROM (
        SELECT incident_id
        FROM assignments
        WHERE status IN ('assigned', 'arrived')
        GROUP BY incident_id
        HAVING COUNT(*) > 1
    ) dup_incs) AS double_assigned_incidents;

-- ---------------------------------------------------------------------
-- v_operator_utilization  (NEW - decided D6 Option B, to be written)
--   Grain : ONE ROW PER OPERATOR (every row in operators, even with
--           zero missions - hence LEFT JOIN assignments).
--   Cols  : operator_id,
--           mission_count     - all assignments ever for this operator
--           mission_seconds   - SUM(assigned_at -> resolved_at),
--                               active missions count until NOW()
--           account_age_seconds - NOW() - users.created_at.
--                               *** PROXY DENOMINATOR *** The schema
--                               records no duty intervals, so this
--                               includes off-duty time since the
--                               account was created. Label it as a
--                               proxy wherever the number is shown.
--           mission_share     - mission_seconds / account_age_seconds
--                               (0 when account_age_seconds = 0)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_operator_utilization AS
SELECT
    r.operator_id,
    r.mission_count,
    r.mission_seconds,
    r.account_age_seconds,
    COALESCE(r.mission_seconds / NULLIF(r.account_age_seconds, 0), 0) AS mission_share
FROM (
     SELECT
         o.operator_id,
         COUNT(a.assignment_id) AS mission_count,
         COALESCE(SUM(TIMESTAMPDIFF(SECOND, a.assigned_at, COALESCE(a.resolved_at, NOW()))), 0) AS mission_seconds,
         TIMESTAMPDIFF(SECOND, u.created_at, NOW()) AS account_age_seconds
     FROM operators o
     JOIN users u ON u.user_id = o.operator_id
     LEFT JOIN assignments a ON a.operator_id = o.operator_id

     GROUP BY o.operator_id, u.created_at
) AS r;


