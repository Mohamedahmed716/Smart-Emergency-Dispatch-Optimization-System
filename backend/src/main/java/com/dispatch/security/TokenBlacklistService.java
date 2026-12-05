package com.dispatch.security;

import org.springframework.stereotype.Service;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class TokenBlacklistService {

    private final ConcurrentHashMap<String, Instant> revokedTokens = new ConcurrentHashMap<>();

    public void revoke(String jti, Instant expiresAt) {
        if (jti == null || jti.isBlank()) {
            return;
        }
        Instant now = Instant.now();
        Instant effectiveExpiry = expiresAt != null ? expiresAt : now.plus(24, ChronoUnit.HOURS);
        revokedTokens.put(jti, effectiveExpiry);
        revokedTokens.entrySet().removeIf(entry -> entry.getValue().isBefore(now));
    }

    public boolean isRevoked(String jti) {
        if (jti == null || jti.isBlank()) {
            return false;
        }
        Instant expiry = revokedTokens.get(jti);
        if (expiry == null) {
            return false;
        }
        if (expiry.isBefore(Instant.now())) {
            revokedTokens.remove(jti, expiry);
            return false;
        }
        return true;
    }
}
