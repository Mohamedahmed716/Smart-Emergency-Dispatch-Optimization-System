package com.dispatch.dto;

import java.util.List;

public record PagedResponse<T>(
        List<T> items,
        int page,
        int limit,
        long total
) {}
