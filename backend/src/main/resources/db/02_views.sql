CREATE OR REPLACE VIEW v_response_time_stats AS
SELECT
    COALESCE(AVG(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS avg_response_seconds,
    COALESCE(MIN(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS min_response_seconds,
    COALESCE(MAX(TIMESTAMPDIFF(MICROSECOND, i.reported_at, a.arrived_at) / 1000000.0), 0.0) AS max_response_seconds
FROM assignments a
JOIN incidents i ON i.incident_id = a.incident_id
WHERE a.arrived_at IS NOT NULL;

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

CREATE OR REPLACE VIEW v_incidents_per_hour AS
SELECT
    DATE_FORMAT(reported_at, '%Y-%m-%dT%H:00:00Z') AS hour_bucket,
    COUNT(*) AS incident_count
FROM incidents
GROUP BY DATE_FORMAT(reported_at, '%Y-%m-%dT%H:00:00Z');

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