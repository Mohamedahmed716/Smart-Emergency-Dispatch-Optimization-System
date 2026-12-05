package com.dispatch.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Optional;
import java.util.UUID;

@Service
public class JwtService {

    public record ParsedToken(UserPrincipal principal, Instant expiresAt) {}

    private final SecretKey signingKey;
    private final long expirationMs;
    private final TokenBlacklistService tokenBlacklistService;

    public JwtService(
            @Value("${app.jwt.secret}") String secret,
            @Value("${app.jwt.expiration-ms:86400000}") long expirationMs,
            TokenBlacklistService tokenBlacklistService
    ) {
        this.signingKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.expirationMs = expirationMs;
        this.tokenBlacklistService = tokenBlacklistService;
    }

    public String generateToken(long userId, String email, Role role) {
        Instant now = Instant.now();
        Instant exp = now.plusMillis(expirationMs);
        String jti = UUID.randomUUID().toString();

        return Jwts.builder()
                .id(jti)
                .subject(String.valueOf(userId))
                .claim("email", email)
                .claim("role", role.dbValue())
                .issuedAt(Date.from(now))
                .expiration(Date.from(exp))
                .signWith(signingKey)
                .compact();
    }

    public Optional<ParsedToken> parseAndValidate(String token) {
        if (token == null || token.isBlank()) {
            return Optional.empty();
        }
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(signingKey)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            String jti = claims.getId();
            if (tokenBlacklistService.isRevoked(jti)) {
                return Optional.empty();
            }

            long userId = Long.parseLong(claims.getSubject());
            String email = claims.get("email", String.class);
            Role role = Role.fromString(claims.get("role", String.class));
            Date expiration = claims.getExpiration();
            Instant expiresAt = expiration != null ? expiration.toInstant() : null;

            UserPrincipal principal = new UserPrincipal(userId, email, role, jti);
            return Optional.of(new ParsedToken(principal, expiresAt));
        } catch (JwtException | IllegalArgumentException ex) {
            return Optional.empty();
        }
    }
}
