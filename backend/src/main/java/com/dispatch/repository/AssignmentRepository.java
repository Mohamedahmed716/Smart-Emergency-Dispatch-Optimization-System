package com.dispatch.repository;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.PagedResponse;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.sql.CallableStatement;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public class AssignmentRepository {

    public record DispatchResult(long assignmentId, long incidentId, long operatorId) {
    }

    /**
     * assignments.status is a GENERATED column (derived from arrived_at / resolved_at),
     * so it is only ever read here, never written.
     * inc_status is the status of the incident's most recent assignment.
     */
    private static final String BASE_SELECT = """
            SELECT a.assignment_id AS id,
                   a.incident_id,
                   a.operator_id,
                   u.full_name AS operator_name,
                   a.status,
                   a.assigned_at,
                   a.arrived_at,
                   a.resolved_at,
                   i.citizen_id AS inc_citizen_id,
                   i.lat AS inc_latitude,
                   i.lng AS inc_longitude,
                   i.severity AS inc_severity,
                   i.description AS inc_description,
                   (SELECT a2.status
                      FROM assignments a2
                     WHERE a2.incident_id = i.incident_id
                     ORDER BY a2.assignment_id DESC
                     LIMIT 1) AS inc_status,
                   i.reported_at AS inc_created_at
            FROM assignments a
            JOIN users u ON u.user_id = a.operator_id
            JOIN incidents i ON i.incident_id = a.incident_id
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
     * The procedure itself must be updated to the new schema (operators.duty_status, incidents.lat/lng, etc.).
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
                BASE_SELECT + " WHERE a.assignment_id = :id",
                new MapSqlParameterSource("id", id),
                ASSIGNMENT_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public Optional<AssignmentResponse> findActiveByOperatorId(long operatorId) {
        List<AssignmentResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE a.operator_id = :operatorId AND a.resolved_at IS NULL LIMIT 1",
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
                BASE_SELECT + where + " ORDER BY a.assigned_at DESC, a.assignment_id DESC LIMIT :limit OFFSET :offset",
                params,
                ASSIGNMENT_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    /**
     * Sets arrived_at; the generated status column flips to 'arrived' on its own.
     * Incident state is derived from its latest assignment, so nothing else to update.
     */
    public int markArrived(long assignmentId) {
        return namedJdbc.getJdbcTemplate().update(
                "UPDATE assignments SET arrived_at = CURRENT_TIMESTAMP "
                        + "WHERE assignment_id = ? AND arrived_at IS NULL AND resolved_at IS NULL",
                assignmentId
        );
    }

    /**
     * Sets resolved_at (requires arrived_at, per chk_assignments_times) and frees the operator.
     */
    @Transactional
    public int markResolved(long assignmentId, long operatorId) {
        int updated = namedJdbc.getJdbcTemplate().update(
                "UPDATE assignments SET resolved_at = CURRENT_TIMESTAMP "
                        + "WHERE assignment_id = ? AND arrived_at IS NOT NULL AND resolved_at IS NULL",
                assignmentId
        );
        if (updated > 0) {
            namedJdbc.getJdbcTemplate().update(
                    "UPDATE operators SET duty_status = 'available' WHERE operator_id = ?",
                    operatorId
            );
        }
        return updated;
    }
}