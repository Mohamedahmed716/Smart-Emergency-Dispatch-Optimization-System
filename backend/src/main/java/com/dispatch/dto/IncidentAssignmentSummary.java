package com.dispatch.dto;

import java.time.Instant;

public record IncidentAssignmentSummary(
        long assignmentId,
        long operatorId,
        String operatorName,
        String status,
        Instant assignedAt,
        Instant arrivedAt,
        Instant resolvedAt
) {}
