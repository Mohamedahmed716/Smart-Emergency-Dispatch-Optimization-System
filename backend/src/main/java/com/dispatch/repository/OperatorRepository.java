package com.dispatch.repository;

import com.dispatch.dto.OperatorLocationUpdate;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

@Repository
public class OperatorRepository {

    private static final String FROM_CLAUSE = """
            FROM operators o
            JOIN users u ON u.user_id = o.operator_id
            LEFT JOIN assignments a
                   ON a.operator_id = o.operator_id
                  AND a.resolved_at IS NULL
            """;

    private static final String BASE_SELECT = """
            SELECT o.operator_id,
                   u.full_name,
                   u.email,
                   o.duty_status,
                   o.current_lat,
                   o.current_lng,
                   a.assignment_id AS active_assignment_id,
                   a.incident_id AS active_incident_id
            """ + FROM_CLAUSE;

    private static final RowMapper<OperatorResponse> OPERATOR_ROW_MAPPER = (rs, rowNum) -> {
        long activeAssignId = rs.getLong("active_assignment_id");
        Long activeAssignmentId = rs.wasNull() ? null : activeAssignId;
        long activeIncId = rs.getLong("active_incident_id");
        Long activeIncidentId = rs.wasNull() ? null : activeIncId;

        return new OperatorResponse(
                rs.getLong("operator_id"),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("duty_status"),
                rs.getBigDecimal("current_lat"),
                rs.getBigDecimal("current_lng"),
                null,
                activeAssignmentId,
                activeIncidentId
        );
    };

    private final NamedParameterJdbcTemplate namedJdbc;

    public OperatorRepository(NamedParameterJdbcTemplate namedJdbc) {
        this.namedJdbc = namedJdbc;
    }

    public void createForUser(long userId, String badgeCode) {
        namedJdbc.update(
                "INSERT INTO operators (operator_id, badge_code, duty_status) VALUES (:userId, :badgeCode, 'off_duty')",
                new MapSqlParameterSource()
                        .addValue("userId", userId)
                        .addValue("badgeCode", badgeCode)
        );
    }

    public Optional<OperatorResponse> findByUserId(long userId) {
        List<OperatorResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE o.operator_id = :userId",
                new MapSqlParameterSource("userId", userId),
                OPERATOR_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public PagedResponse<OperatorResponse> findAll(List<String> statuses, int page, int limit) {
        MapSqlParameterSource params = new MapSqlParameterSource();
        StringBuilder where = new StringBuilder(" WHERE 1=1");
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND o.duty_status IN (:statuses)");
            params.addValue("statuses", statuses);
        }

        Long total = namedJdbc.queryForObject(
                "SELECT COUNT(*) FROM operators o" + where,
                params,
                Long.class
        );
        long totalCount = total != null ? total : 0L;

        params.addValue("limit", limit);
        params.addValue("offset", (page - 1) * limit);

        List<OperatorResponse> items = namedJdbc.query(
                BASE_SELECT + where + " ORDER BY o.operator_id ASC LIMIT :limit OFFSET :offset",
                params,
                OPERATOR_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    public void updateStatus(long userId, String status) {
        namedJdbc.update(
                "UPDATE operators SET duty_status = :status WHERE operator_id = :userId",
                new MapSqlParameterSource()
                        .addValue("status", status)
                        .addValue("userId", userId)
        );
    }

    public void updateLocation(long userId, BigDecimal lat, BigDecimal lng) {
        namedJdbc.update(
                "UPDATE operators SET current_lat = :lat, current_lng = :lng WHERE operator_id = :userId",
                new MapSqlParameterSource()
                        .addValue("lat", lat)
                        .addValue("lng", lng)
                        .addValue("userId", userId)
        );
    }

    public void batchUpdateLocations(List<OperatorLocationUpdate> updates) {
        if (updates.isEmpty()) {
            return;
        }
        namedJdbc.getJdbcTemplate().batchUpdate(
                "UPDATE operators SET current_lat = ?, current_lng = ? WHERE operator_id = ?",
                updates,
                500,
                (ps, u) -> {
                    ps.setBigDecimal(1, u.lat());
                    ps.setBigDecimal(2, u.lng());
                    ps.setLong(3, u.userId());
                }
        );
    }

    public boolean hasAvailableOperatorsWithLocation() {
        Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                "SELECT EXISTS(SELECT 1 FROM operators WHERE duty_status = 'available' "
                        + "AND current_lat IS NOT NULL AND current_lng IS NOT NULL)",
                Integer.class
        );
        return exists != null && exists == 1;
    }
}
