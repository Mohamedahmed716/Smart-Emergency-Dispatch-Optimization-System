package com.dispatch.repository;

import com.dispatch.dto.IncidentAssignmentSummary;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.security.Role;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.sql.PreparedStatement;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Objects;
import java.util.Optional;

/**
 * The incidents table no longer stores a status or lifecycle timestamps.
 * Both are derived from the incident's most recent assignment (alias "a"):
 * no assignment -> 'pending', otherwise the assignment's generated status.
 */
@Repository
public class IncidentRepository {

    /** Derived incident status: pending / assigned / arrived / resolved. */
    private static final String STATUS_EXPR = "COALESCE(a.status, 'pending')";

    /** Pending incidents keep aging until now; otherwise aging stops at assignment time. */
    private static final String EFFECTIVE_PRIORITY_EXPR =
            "ROUND(i.severity * 10.0 + (TIMESTAMPDIFF(SECOND, i.reported_at, COALESCE(a.assigned_at, NOW(3))) / 60.0) * 2.0, 2)";

    private static final String FROM_CLAUSE = """
            FROM incidents i
            LEFT JOIN assignments a
                   ON a.assignment_id = (
                       SELECT MAX(a2.assignment_id)
                       FROM assignments a2
                       WHERE a2.incident_id = i.incident_id
                   )
            LEFT JOIN users op_u ON op_u.user_id = a.operator_id
            """;

    private static final String BASE_SELECT = """
            SELECT i.incident_id AS id,
                   i.citizen_id,
                   i.lat AS latitude,
                   i.lng AS longitude,
                   i.severity,
                   i.description,
                   %s AS status,
                   %s AS effective_priority,
                   i.reported_at AS created_at,
                   a.assignment_id,
                   a.operator_id AS assignment_operator_id,
                   op_u.full_name AS assignment_operator_name,
                   a.status AS assignment_status,
                   a.assigned_at AS assignment_assigned_at,
                   a.arrived_at AS assignment_arrived_at,
                   a.resolved_at AS assignment_resolved_at
            """.formatted(STATUS_EXPR, EFFECTIVE_PRIORITY_EXPR) + FROM_CLAUSE;

    private static final RowMapper<IncidentResponse> INCIDENT_ROW_MAPPER = (rs, rowNum) -> {
        long assignId = rs.getLong("assignment_id");
        IncidentAssignmentSummary assignmentSummary = null;
        if (!rs.wasNull()) {
            assignmentSummary = new IncidentAssignmentSummary(
                    assignId,
                    rs.getLong("assignment_operator_id"),
                    rs.getString("assignment_operator_name"),
                    rs.getString("assignment_status"),
                    toInstant(rs.getTimestamp("assignment_assigned_at")),
                    toInstant(rs.getTimestamp("assignment_arrived_at")),
                    toInstant(rs.getTimestamp("assignment_resolved_at"))
            );
        }

        return new IncidentResponse(
                rs.getLong("id"),
                rs.getLong("citizen_id"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                rs.getInt("severity"),
                rs.getString("description"),
                rs.getString("status"),
                rs.getDouble("effective_priority"),
                toInstant(rs.getTimestamp("created_at")),
                // incident-level lifecycle timestamps now come from the latest assignment
                toInstant(rs.getTimestamp("assignment_assigned_at")),
                toInstant(rs.getTimestamp("assignment_arrived_at")),
                toInstant(rs.getTimestamp("assignment_resolved_at")),
                assignmentSummary
        );
    };

    private static Instant toInstant(Timestamp ts) {
        return ts != null ? ts.toInstant() : null;
    }

    private final NamedParameterJdbcTemplate namedJdbc;

    public IncidentRepository(NamedParameterJdbcTemplate namedJdbc) {
        this.namedJdbc = namedJdbc;
    }

    public long insert(long citizenId, BigDecimal lat, BigDecimal lng, int severity, String description) {
        KeyHolder keyHolder = new GeneratedKeyHolder();
        namedJdbc.getJdbcTemplate().update(con -> {
            PreparedStatement ps = con.prepareStatement(
                    "INSERT INTO incidents (citizen_id, lat, lng, severity, description) VALUES (?, ?, ?, ?, ?)",
                    new String[]{"incident_id"}
            );
            ps.setLong(1, citizenId);
            ps.setBigDecimal(2, lat);
            ps.setBigDecimal(3, lng);
            ps.setInt(4, severity);
            ps.setString(5, description.trim());
            return ps;
        }, keyHolder);
        return Objects.requireNonNull(keyHolder.getKey()).longValue();
    }

    public Optional<IncidentResponse> findById(long id) {
        List<IncidentResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE i.incident_id = :id",
                new MapSqlParameterSource("id", id),
                INCIDENT_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public PagedResponse<IncidentResponse> findByCitizenId(long citizenId, List<String> statuses, int page, int limit) {
        MapSqlParameterSource params = new MapSqlParameterSource("citizenId", citizenId);
        StringBuilder where = new StringBuilder(" WHERE i.citizen_id = :citizenId");
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND ").append(STATUS_EXPR).append(" IN (:statuses)");
            params.addValue("statuses", statuses);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) " + FROM_CLAUSE + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        params.addValue("limit", limit);
        params.addValue("offset", (page - 1) * limit);

        List<IncidentResponse> items = namedJdbc.query(
                BASE_SELECT + where + " ORDER BY i.reported_at DESC, i.incident_id DESC LIMIT :limit OFFSET :offset",
                params,
                INCIDENT_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    public PagedResponse<IncidentResponse> findAll(
            Integer minSeverity,
            Integer maxSeverity,
            List<String> statuses,
            String sort,
            int page,
            int limit
    ) {
        MapSqlParameterSource params = new MapSqlParameterSource();
        StringBuilder where = new StringBuilder(" WHERE 1=1");
        if (minSeverity != null) {
            where.append(" AND i.severity >= :minSeverity");
            params.addValue("minSeverity", minSeverity);
        }
        if (maxSeverity != null) {
            where.append(" AND i.severity <= :maxSeverity");
            params.addValue("maxSeverity", maxSeverity);
        }
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND ").append(STATUS_EXPR).append(" IN (:statuses)");
            params.addValue("statuses", statuses);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) " + FROM_CLAUSE + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        String orderBy = "priority".equalsIgnoreCase(sort)
                ? " ORDER BY effective_priority DESC, i.reported_at ASC, i.incident_id ASC"
                : " ORDER BY i.reported_at DESC, i.incident_id DESC";

        params.addValue("limit", limit);
        params.addValue("offset", (page - 1) * limit);

        List<IncidentResponse> items = namedJdbc.query(
                BASE_SELECT + where + orderBy + " LIMIT :limit OFFSET :offset",
                params,
                INCIDENT_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    public boolean canAccessIncident(long incidentId, long userId, Role role) {
        if (role == Role.ADMIN) {
            return true;
        }
        if (role == Role.CITIZEN) {
            Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                    "SELECT EXISTS(SELECT 1 FROM incidents WHERE incident_id = ? AND citizen_id = ?)",
                    Integer.class,
                    incidentId,
                    userId
            );
            return exists != null && exists == 1;
        }
        if (role == Role.OPERATOR) {
            Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                    "SELECT EXISTS(SELECT 1 FROM assignments WHERE incident_id = ? AND operator_id = ?)",
                    Integer.class,
                    incidentId,
                    userId
            );
            return exists != null && exists == 1;
        }
        return false;
    }

    /** An incident is pending when it has never been assigned. */
    public boolean hasPendingIncidents() {
        Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                "SELECT EXISTS(SELECT 1 FROM incidents i "
                        + "WHERE NOT EXISTS (SELECT 1 FROM assignments a WHERE a.incident_id = i.incident_id))",
                Integer.class
        );
        return exists != null && exists == 1;
    }
}