package com.dispatch.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record OperatorResponse(
        long userId,
        String name,
        String email,
        String status,
        BigDecimal lat,
        BigDecimal lng,
        Instant updatedAt,
        Long activeAssignmentId,
        Long activeIncidentId
) {}
