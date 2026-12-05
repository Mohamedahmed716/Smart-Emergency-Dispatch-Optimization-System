package com.dispatch.security;

import com.dispatch.exception.BadRequestException;

public enum Role {
    CITIZEN("citizen"),
    OPERATOR("operator"),
    ADMIN("admin");

    private final String dbValue;

    Role(String dbValue) {
        this.dbValue = dbValue;
    }

    public String dbValue() {
        return dbValue;
    }

    public String authority() {
        return "ROLE_" + name();
    }

    public static Role fromString(String value) {
        if (value == null || value.isBlank()) {
            throw new BadRequestException("INVALID_ROLE", "Role is required");
        }
        for (Role role : values()) {
            if (role.dbValue.equalsIgnoreCase(value.trim()) || role.name().equalsIgnoreCase(value.trim())) {
                return role;
            }
        }
        throw new BadRequestException("INVALID_ROLE", "Unsupported role: " + value);
    }
}
