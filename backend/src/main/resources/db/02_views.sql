CREATE OR REPLACE VIEW v_response_time_stats AS
SELECT
    COALESCE(AVG(TIMESTAMPDIFF(MICROSECOND, i.created_at, a.arrived_at) / 1000000.0), 0.0) AS avg_response_seconds,
    COALESCE(MIN(TIMESTAMPDIFF(MICROSECOND, i.created_at, a.arrived_at) / 1000000.0), 0.0) AS min_response_seconds,
    COALESCE(MAX(TIMESTAMPDIFF(MICROSECOND, i.created_at, a.arrived_at) / 1000000.0), 0.0) AS max_response_seconds
FROM assignments a
JOIN incidents i ON i.id = a.incident_id
WHERE a.arrived_at IS NOT NULL;

CREATE OR REPLACE VIEW v_unit_utilization AS
SELECT
    COALESCE(SUM(CASE WHEN status IN ('available', 'busy') THEN 1 ELSE 0 END), 0) AS on_duty,
    COALESCE(SUM(CASE WHEN status = 'busy' THEN 1 ELSE 0 END), 0) AS busy,
    COALESCE(SUM(CASE WHEN status = 'available' THEN 1 ELSE 0 END), 0) AS available,
    COALESCE(SUM(CASE WHEN status = 'off_duty' THEN 1 ELSE 0 END), 0) AS off_duty,
    CASE
        WHEN COALESCE(SUM(CASE WHEN status IN ('available', 'busy') THEN 1 ELSE 0 END), 0) = 0 THEN 0.0
        ELSE ROUND(
            SUM(CASE WHEN status = 'busy' THEN 1 ELSE 0 END) * 1.0
            / SUM(CASE WHEN status IN ('available', 'busy') THEN 1 ELSE 0 END),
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
FROM incidents;

CREATE OR REPLACE VIEW v_incidents_per_hour AS
SELECT
    DATE_FORMAT(created_at, '%Y-%m-%dT%H:00:00Z') AS hour_bucket,
    COUNT(*) AS incident_count
FROM incidents
GROUP BY DATE_FORMAT(created_at, '%Y-%m-%dT%H:00:00Z');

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
