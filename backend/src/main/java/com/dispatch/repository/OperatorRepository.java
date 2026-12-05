package com.dispatch.repository;

import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.util.List;
import java.util.Optional;

@Repository
public class OperatorRepository {

    private static final String BASE_SELECT = """
            SELECT o.user_id,
                   u.name,
                   u.email,
                   o.status,
                   o.latitude,
                   o.longitude,
                   o.updated_at,
                   a.id AS active_assignment_id,
                   a.incident_id AS active_incident_id
            FROM operators o
            JOIN users u ON u.id = o.user_id
            LEFT JOIN assignments a
                   ON a.operator_id = o.user_id
                  AND a.status IN ('assigned', 'arrived')
            """;

    private static final RowMapper<OperatorResponse> OPERATOR_ROW_MAPPER = (rs, rowNum) -> {
        Timestamp updated = rs.getTimestamp("updated_at");
        long activeAssignId = rs.getLong("active_assignment_id");
        Long activeAssignmentId = rs.wasNull() ? null : activeAssignId;
        long activeIncId = rs.getLong("active_incident_id");
        Long activeIncidentId = rs.wasNull() ? null : activeIncId;

        return new OperatorResponse(
                rs.getLong("user_id"),
                rs.getString("name"),
                rs.getString("email"),
                rs.getString("status"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                updated != null ? updated.toInstant() : null,
                activeAssignmentId,
                activeIncidentId
        );
    };

    private final NamedParameterJdbcTemplate namedJdbc;

    public OperatorRepository(NamedParameterJdbcTemplate namedJdbc) {
        this.namedJdbc = namedJdbc;
    }

    public void createForUser(long userId) {
        namedJdbc.update(
                "INSERT INTO operators (user_id, status) VALUES (:userId, 'off_duty')",
                new MapSqlParameterSource("userId", userId)
        );
    }

    public Optional<OperatorResponse> findByUserId(long userId) {
        List<OperatorResponse> rows = namedJdbc.query(
                BASE_SELECT + " WHERE o.user_id = :userId",
                new MapSqlParameterSource("userId", userId),
                OPERATOR_ROW_MAPPER
        );
        return rows.stream().findFirst();
    }

    public PagedResponse<OperatorResponse> findAll(List<String> statuses, int page, int limit) {
        MapSqlParameterSource params = new MapSqlParameterSource();
        StringBuilder where = new StringBuilder(" WHERE 1=1");
        if (statuses != null && !statuses.isEmpty()) {
            where.append(" AND o.status IN (:statuses)");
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
                BASE_SELECT + where + " ORDER BY o.user_id ASC LIMIT :limit OFFSET :offset",
                params,
                OPERATOR_ROW_MAPPER
        );
        return new PagedResponse<>(items, page, limit, totalCount);
    }

    public void updateStatus(long userId, String status) {
        namedJdbc.update(
                "UPDATE operators SET status = :status, updated_at = NOW(3) WHERE user_id = :userId",
                new MapSqlParameterSource()
                        .addValue("status", status)
                        .addValue("userId", userId)
        );
    }

    public void updateLocation(long userId, BigDecimal lat, BigDecimal lng) {
        namedJdbc.update(
                "UPDATE operators SET latitude = :lat, longitude = :lng, updated_at = NOW(3) WHERE user_id = :userId",
                new MapSqlParameterSource()
                        .addValue("lat", lat)
                        .addValue("lng", lng)
                        .addValue("userId", userId)
        );
    }

    public boolean hasAvailableOperatorsWithLocation() {
        Integer exists = namedJdbc.getJdbcTemplate().queryForObject(
                "SELECT EXISTS(SELECT 1 FROM operators WHERE status = 'available' AND latitude IS NOT NULL AND longitude IS NOT NULL)",
                Integer.class
        );
        return exists != null && exists == 1;
    }
}
