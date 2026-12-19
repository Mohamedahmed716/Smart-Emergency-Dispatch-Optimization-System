package com.dispatch.dto;

import java.math.BigDecimal;
import java.time.Instant;

public record OperatorLocationUpdate(
        long userId,
        BigDecimal lat,
        BigDecimal lng,
        Instant updatedAt
) {}
