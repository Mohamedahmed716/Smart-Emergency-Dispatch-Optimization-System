package com.dispatch.dto;

public record DispatchTriggerResponse(
        boolean dispatched,
        AssignmentResponse assignment
) {}
