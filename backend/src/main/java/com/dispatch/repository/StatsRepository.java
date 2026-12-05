package com.dispatch.repository;

import com.dispatch.dto.StatsResponse;
import com.dispatch.dto.StatsResponse.HourlyIncidentCount;
import com.dispatch.dto.StatsResponse.IncidentCounts;
import com.dispatch.dto.StatsResponse.ResponseTimeSeconds;
import com.dispatch.dto.StatsResponse.UnitUtilization;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.List;

/**
 * Reads from the v_* reporting views. Those views must be (re)created against the new schema;
 * the column names they expose are unchanged from what this class expects.
 */
@Repository
public class StatsRepository {

    public record DoubleAssignmentCheck(long doubleAssignedOperators, long doubleAssignedIncidents) {}

    private final JdbcTemplate jdbcTemplate;

    public StatsRepository(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    public StatsResponse getStats(int hours) {
        ResponseTimeSeconds responseTime = jdbcTemplate.queryForObject(
                "SELECT avg_response_seconds, min_response_seconds, max_response_seconds FROM v_response_time_stats",
                (rs, rowNum) -> new ResponseTimeSeconds(
                        rs.getDouble("avg_response_seconds"),
                        rs.getDouble("min_response_seconds"),
                        rs.getDouble("max_response_seconds")
                )
        );

        UnitUtilization utilization = jdbcTemplate.queryForObject(
                "SELECT on_duty, busy, available, off_duty, utilization_rate FROM v_unit_utilization",
                (rs, rowNum) -> new UnitUtilization(
                        rs.getLong("on_duty"),
                        rs.getLong("busy"),
                        rs.getLong("available"),
                        rs.getLong("off_duty"),
                        rs.getDouble("utilization_rate")
                )
        );

        IncidentCounts incidentCounts = jdbcTemplate.queryForObject(
                "SELECT pending, assigned, arrived, resolved FROM v_incident_status_counts",
                (rs, rowNum) -> new IncidentCounts(
                        rs.getLong("pending"),
                        rs.getLong("assigned"),
                        rs.getLong("arrived"),
                        rs.getLong("resolved")
                )
        );

        List<HourlyIncidentCount> perHour = jdbcTemplate.query(
                """
                SELECT hour_bucket, incident_count
                FROM v_incidents_per_hour
                WHERE STR_TO_DATE(hour_bucket, '%Y-%m-%dT%H:%i:%sZ') >= DATE_SUB(UTC_TIMESTAMP(), INTERVAL ? HOUR)
                ORDER BY hour_bucket ASC
                """,
                (rs, rowNum) -> new HourlyIncidentCount(
                        rs.getString("hour_bucket"),
                        rs.getLong("incident_count")
                ),
                hours
        );

        return new StatsResponse(responseTime, utilization, incidentCounts, perHour);
    }

    public boolean isDatabaseUp() {
        Integer result = jdbcTemplate.queryForObject("SELECT 1", Integer.class);
        return result != null && result == 1;
    }

    public DoubleAssignmentCheck getDoubleAssignmentCheck() {
        return jdbcTemplate.queryForObject(
                "SELECT double_assigned_operators, double_assigned_incidents FROM v_double_assignment_check",
                (rs, rowNum) -> new DoubleAssignmentCheck(
                        rs.getLong("double_assigned_operators"),
                        rs.getLong("double_assigned_incidents")
                )
        );
    }
}