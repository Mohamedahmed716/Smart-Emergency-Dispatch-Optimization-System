package com.dispatch.dto;

import jakarta.validation.constraints.NotBlank;

public record UpdateOperatorStatusRequest(
        @NotBlank(message = "Status is required")
        String status
) {}
