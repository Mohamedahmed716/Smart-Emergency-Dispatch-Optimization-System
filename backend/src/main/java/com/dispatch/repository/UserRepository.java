package com.dispatch.repository;

import com.dispatch.security.Role;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

import java.sql.PreparedStatement;
import java.sql.Statement;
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
            String passwordHash,
            Role role,
            Instant createdAt
    ) {}

    private static final RowMapper<UserRecord> USER_ROW_MAPPER = (rs, rowNum) -> {
        Timestamp ts = rs.getTimestamp("created_at");
        return new UserRecord(
                rs.getLong("id"),
                rs.getString("name"),
                rs.getString("email"),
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
                "SELECT id, name, email, password_hash, role, created_at FROM users WHERE email = ?",
                USER_ROW_MAPPER,
                email.trim().toLowerCase()
        );
        return rows.stream().findFirst();
    }

    public Optional<UserRecord> findById(long id) {
        List<UserRecord> rows = jdbcTemplate.query(
                "SELECT id, name, email, password_hash, role, created_at FROM users WHERE id = ?",
                USER_ROW_MAPPER,
                id
        );
        return rows.stream().findFirst();
    }

    public long insert(String name, String email, String passwordHash, Role role) {
        KeyHolder keyHolder = new GeneratedKeyHolder();
        jdbcTemplate.update(con -> {
            PreparedStatement ps = con.prepareStatement(
                    "INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)",
                    Statement.RETURN_GENERATED_KEYS
            );
            ps.setString(1, name.trim());
            ps.setString(2, email.trim().toLowerCase());
            ps.setString(3, passwordHash);
            ps.setString(4, role.dbValue());
            return ps;
        }, keyHolder);
        return Objects.requireNonNull(keyHolder.getKey()).longValue();
    }
}
