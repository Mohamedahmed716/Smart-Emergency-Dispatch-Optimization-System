package com.dispatch.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record IncidentResponse(
        long id,
        long citizenId,
        BigDecimal lat,
        BigDecimal lng,
        int severity,
        String description,
        String status,
        double effectivePriority,
        Instant createdAt,
        Instant assignedAt,
        Instant arrivedAt,
        Instant resolvedAt,
        IncidentAssignmentSummary assignment
) {}
