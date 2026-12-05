package com.dispatch.repository;

import com.dispatch.security.Role;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

import java.sql.PreparedStatement;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Objects;
import java.util.Optional;

@Repository
public class UserRepository {

    public record UserRecord(
            long id,
            String name,
            String email,
            String phone,
            String passwordHash,
            Role role,
            Instant createdAt
    ) {}

    private static final String SELECT_COLUMNS =
            "SELECT user_id, full_name, email, phone, password_hash, role, created_at FROM users";

    private static final RowMapper<UserRecord> USER_ROW_MAPPER = (rs, rowNum) -> {
        Timestamp ts = rs.getTimestamp("created_at");
        return new UserRecord(
                rs.getLong("user_id"),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("phone"),
                rs.getString("password_hash"),
                Role.fromString(rs.getString("role")),
                ts != null ? ts.toInstant() : null
        );
    };

    private final JdbcTemplate jdbcTemplate;

    public UserRepository(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    public Optional<UserRecord> findByEmail(String email) {
        List<UserRecord> rows = jdbcTemplate.query(
                SELECT_COLUMNS + " WHERE email = ?",
                USER_ROW_MAPPER,
                email.trim().toLowerCase()
        );
        return rows.stream().findFirst();
    }

    public Optional<UserRecord> findByPhone(String phone) {
        List<UserRecord> rows = jdbcTemplate.query(
                SELECT_COLUMNS + " WHERE phone = ?",
                USER_ROW_MAPPER,
                phone.trim()
        );
        return rows.stream().findFirst();
    }

    public Optional<UserRecord> findById(long id) {
        List<UserRecord> rows = jdbcTemplate.query(
                SELECT_COLUMNS + " WHERE user_id = ?",
                USER_ROW_MAPPER,
                id
        );
        return rows.stream().findFirst();
    }

    /** email and phone are both nullable/unique in the schema; pass null for whichever is not provided. */
    public long insert(String name, String email, String phone, String passwordHash, Role role) {
        KeyHolder keyHolder = new GeneratedKeyHolder();
        jdbcTemplate.update(con -> {
            PreparedStatement ps = con.prepareStatement(
                    "INSERT INTO users (full_name, email, phone, password_hash, role) VALUES (?, ?, ?, ?, ?)",
                    new String[]{"user_id"}
            );
            ps.setString(1, name.trim());
            ps.setString(2, email != null ? email.trim().toLowerCase() : null);
            ps.setString(3, phone != null ? phone.trim() : null);
            ps.setString(4, passwordHash);
            ps.setString(5, role.dbValue());
            return ps;
        }, keyHolder);
        return Objects.requireNonNull(keyHolder.getKey()).longValue();
    }
}