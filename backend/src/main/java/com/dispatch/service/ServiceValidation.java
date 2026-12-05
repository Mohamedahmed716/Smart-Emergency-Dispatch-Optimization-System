package com.dispatch.service;

import com.dispatch.exception.BadRequestException;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;

final class ServiceValidation {

    private ServiceValidation() {
    }

    static List<String> parseAllowedStatuses(String rawStatus, Set<String> allowed) {
        if (rawStatus == null || rawStatus.isBlank()) {
            return List.of();
        }
        String[] parts = rawStatus.split(",");
        List<String> result = new ArrayList<>(parts.length);
        for (String part : parts) {
            String normalized = part.trim().toLowerCase(Locale.ROOT);
            if (normalized.isEmpty()) {
                continue;
            }
            if (!allowed.contains(normalized)) {
                throw new BadRequestException("INVALID_STATUS", "Unsupported status filter: " + part.trim());
            }
            result.add(normalized);
        }
        return result;
    }

    static int normalizePage(int page) {
        if (page < 1) {
            throw new BadRequestException("INVALID_PAGE", "Page must be at least 1");
        }
        return page;
    }

    static int normalizeLimit(int limit, int maxLimit) {
        if (limit < 1 || limit > maxLimit) {
            throw new BadRequestException("INVALID_LIMIT", "Limit must be between 1 and " + maxLimit);
        }
        return limit;
    }
}
