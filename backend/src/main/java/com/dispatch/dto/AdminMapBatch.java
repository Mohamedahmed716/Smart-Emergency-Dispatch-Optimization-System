package com.dispatch.dto;

import java.util.List;

public record AdminMapBatch(
        List<IncidentResponse> incidents,
        List<OperatorResponse> operators,
        List<OperatorLocationUpdate> locations
) {}
