package com.dispatch.dto;

public record AuthResponse(
        String token,
        UserResponse user
) {}
