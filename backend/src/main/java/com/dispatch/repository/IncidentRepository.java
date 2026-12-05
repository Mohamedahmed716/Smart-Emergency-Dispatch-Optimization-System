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

@Repository
public class IncidentRepository {

    private static final String EFFECTIVE_PRIORITY_EXPR = """
            CASE
                WHEN i.status = 'pending' THEN ROUND(i.severity * 10.0 + (TIMESTAMPDIFF(SECOND, i.created_at, NOW(3)) / 60.0) * 2.0, 2)
                ELSE ROUND(i.severity * 10.0 + (TIMESTAMPDIFF(SECOND, i.created_at, COALESCE(i.assigned_at, NOW(3))) / 60.0) * 2.0, 2)
            END
            """;

    private static final String BASE_SELECT = """
            SELECT i.id,
                   i.citizen_id,
                   i.latitude,
                   i.longitude,
                   i.severity,
                   i.description,
                   i.status,
                   """ + EFFECTIVE_PRIORITY_EXPR + """
                   AS effective_priority,
                   i.created_at,
                   i.assigned_at,
                   i.arrived_at,
                   i.resolved_at,
                   a.id AS assignment_id,
                   a.operator_id AS assignment_operator_id,
                   op_u.name AS assignment_operator_name,
                   a.status AS assignment_status,
                   a.assigned_at AS assignment_assigned_at,
                   a.arrived_at AS assignment_arrived_at,
                   a.resolved_at AS assignment_resolved_at
            FROM incidents i
            LEFT JOIN assignments a
                   ON a.id = (
                       SELECT MAX(a2.id)
                       FROM assignments a2
                       WHERE a2.incident_id = i.id
                   )
            LEFT JOIN users op_u ON op_u.id = a.operator_id
            """;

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
                toInstant(rs.getTimestamp("assigned_at")),
                toInstant(rs.getTimestamp("arrived_at")),
                toInstant(rs.getTimestamp("resolved_at")),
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
                    "INSERT INTO incidents (citizen_id, latitude, longitude, severity, description, status) VALUES (?, ?, ?, ?, ?, 'pending')",
                    Statement.RETURN_GENERATED_KEYS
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
                BASE_SELECT + " WHERE i.id = :id",
                new MapSqlParameterSource("id", id),
                INCIDENT_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public PagedResponse<IncidentResponse> findByCitizenId(long citizenId, List<String> statuses, int page, int limit) {
        MapSqlParameterSource params = new MapSqlParameterSource("citizenId", citizenId);
        StringBuilder where = new StringBuilder(" WHERE i.citizen_id = :citizenId");
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND i.status IN (:statuses)");
            params.addValue("statuses", statuses);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) FROM incidents i" + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        params.addValue("limit", limit);
        params.addValue("offset", (page - 1) * limit);

        List<IncidentResponse> items = namedJdbc.query(
                BASE_SELECT + where + " ORDER BY i.created_at DESC, i.id DESC LIMIT :limit OFFSET :offset",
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
            where.append(" AND i.status IN (:statuses)");
            params.addValue("statuses", statuses);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) FROM incidents i" + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        String orderBy = "priority".equalsIgnoreCase(sort)
                ? " ORDER BY effective_priority DESC, i.created_at ASC, i.id ASC"
                : " ORDER BY i.created_at DESC, i.id DESC";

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
                    "SELECT EXISTS(SELECT 1 FROM incidents WHERE id = ? AND citizen_id = ?)",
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

    public boolean hasPendingIncidents() {
        Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                "SELECT EXISTS(SELECT 1 FROM incidents WHERE status = 'pending')",
                Integer.class
        );
        return exists != null && exists == 1;
    }
}
