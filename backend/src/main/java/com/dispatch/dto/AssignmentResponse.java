package com.dispatch.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record AssignmentResponse(
        long id,
        long incidentId,
        long operatorId,
        String operatorName,
        String status,
        Instant assignedAt,
        Instant arrivedAt,
        Instant resolvedAt,
        IncidentInfo incident
) {
    public record IncidentInfo(
            long id,
            long citizenId,
            BigDecimal lat,
            BigDecimal lng,
            int severity,
            String description,
            String status,
            Instant createdAt
    ) {}
}
