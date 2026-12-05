package com.dispatch.repository;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.PagedResponse;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.CallableStatement;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public class AssignmentRepository {

    public record DispatchResult(long assignmentId, long incidentId, long operatorId) {}

    private static final String BASE_SELECT = """
            SELECT a.id,
                   a.incident_id,
                   a.operator_id,
                   u.name AS operator_name,
                   a.status,
                   a.assigned_at,
                   a.arrived_at,
                   a.resolved_at,
                   i.citizen_id AS inc_citizen_id,
                   i.latitude AS inc_latitude,
                   i.longitude AS inc_longitude,
                   i.severity AS inc_severity,
                   i.description AS inc_description,
                   i.status AS inc_status,
                   i.created_at AS inc_created_at
            FROM assignments a
            JOIN users u ON u.id = a.operator_id
            JOIN incidents i ON i.id = a.incident_id
            """;

    private static final RowMapper<AssignmentResponse> ASSIGNMENT_ROW_MAPPER = (rs, rowNum) -> {
        AssignmentResponse.IncidentInfo incidentInfo = new AssignmentResponse.IncidentInfo(
                rs.getLong("incident_id"),
                rs.getLong("inc_citizen_id"),
                rs.getBigDecimal("inc_latitude"),
                rs.getBigDecimal("inc_longitude"),
                rs.getInt("inc_severity"),
                rs.getString("inc_description"),
                rs.getString("inc_status"),
                toInstant(rs.getTimestamp("inc_created_at"))
        );

        return new AssignmentResponse(
                rs.getLong("id"),
                rs.getLong("incident_id"),
                rs.getLong("operator_id"),
                rs.getString("operator_name"),
                rs.getString("status"),
                toInstant(rs.getTimestamp("assigned_at")),
                toInstant(rs.getTimestamp("arrived_at")),
                toInstant(rs.getTimestamp("resolved_at")),
                incidentInfo
        );
    };

    private static Instant toInstant(Timestamp ts) {
        return ts != null ? ts.toInstant() : null;
    }

    private final NamedParameterJdbcTemplate namedJdbc;

    public AssignmentRepository(NamedParameterJdbcTemplate namedJdbc) {
        this.namedJdbc = namedJdbc;
    }

    /**
     * Intentionally non-transactional so sp_dispatch_next manages its own START TRANSACTION / COMMIT / ROLLBACK.
     */
    public Optional<DispatchResult> callDispatchNext() {
        return namedJdbc.getJdbcTemplate().execute(
                con -> {
                    CallableStatement cs = con.prepareCall("{CALL sp_dispatch_next(?, ?, ?)}");
                    cs.registerOutParameter(1, Types.BIGINT);
                    cs.registerOutParameter(2, Types.BIGINT);
                    cs.registerOutParameter(3, Types.BIGINT);
                    return cs;
                },
                (CallableStatement cs) -> {
                    cs.execute();
                    long assignmentId = cs.getLong(1);
                    if (cs.wasNull()) {
                        return Optional.empty();
                    }
                    long incidentId = cs.getLong(2);
                    long operatorId = cs.getLong(3);
                    return Optional.of(new DispatchResult(assignmentId, incidentId, operatorId));
                }
        );
    }

    public Optional<AssignmentResponse> findById(long id) {
        List<AssignmentResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE a.id = :id",
                new MapSqlParameterSource("id", id),
                ASSIGNMENT_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public Optional<AssignmentResponse> findActiveByOperatorId(long operatorId) {
        List<AssignmentResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE a.operator_id = :operatorId AND a.status IN ('assigned', 'arrived') LIMIT 1",
                new MapSqlParameterSource("operatorId", operatorId),
                ASSIGNMENT_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public PagedResponse<AssignmentResponse> findByOperatorId(
            long operatorId,
            List<String> statuses,
            int page,
            int limit
    ) {
        return findFiltered(statuses, operatorId, null, page, limit);
    }

    public PagedResponse<AssignmentResponse> findFiltered(
            List<String> statuses,
            Long operatorId,
            Long incidentId,
            int page,
            int limit
    ) {
        MapSqlParameterSource params = new MapSqlParameterSource();
        StringBuilder where = new StringBuilder(" WHERE 1=1");
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND a.status IN (:statuses)");
            params.addValue("statuses", statuses);
        }
        if (operatorId != null) {
            where.append(" AND a.operator_id = :operatorId");
            params.addValue("operatorId", operatorId);
        }
        if (incidentId != null) {
            where.append(" AND a.incident_id = :incidentId");
            params.addValue("incidentId", incidentId);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) FROM assignments a" + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        params.addValue("limit", limit);
        params.addValue("offset", (page - 1) * limit);

        List<AssignmentResponse> items = namedJdbc.query(
                BASE_SELECT + where + " ORDER BY a.assigned_at DESC, a.id DESC LIMIT :limit OFFSET :offset",
                params,
                ASSIGNMENT_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    public int markArrived(long assignmentId, long incidentId) {
        int updated = namedJdbc.getJdbcTemplate().update(
                "UPDATE assignments SET status = 'arrived', arrived_at = NOW(3) WHERE id = ? AND status = 'assigned'",
                assignmentId
        );
        if (updated > 0) {
            namedJdbc.getJdbcTemplate().update(
                    "UPDATE incidents SET status = 'arrived', arrived_at = NOW(3) WHERE id = ?",
                    incidentId
            );
        }
        return updated;
    }

    public int markResolved(long assignmentId, long incidentId, long operatorId) {
        int updated = namedJdbc.getJdbcTemplate().update(
                "UPDATE assignments SET status = 'resolved', resolved_at = NOW(3) WHERE id = ? AND status = 'arrived'",
                assignmentId
        );
        if (updated > 0) {
            namedJdbc.getJdbcTemplate().update(
                    "UPDATE incidents SET status = 'resolved', resolved_at = NOW(3) WHERE id = ?",
                    incidentId
            );
            namedJdbc.getJdbcTemplate().update(
                    "UPDATE operators SET status = 'available', updated_at = NOW(3) WHERE user_id = ?",
                    operatorId
            );
        }
        return updated;
    }
}
