package com.dispatch.security;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.security.Principal;
import java.util.Collection;
import java.util.List;

public class UserPrincipal implements Principal {

    private final long userId;
    private final String email;
    private final Role role;
    private final String jti;

    public UserPrincipal(long userId, String email, Role role, String jti) {
        this.userId = userId;
        this.email = email;
        this.role = role;
        this.jti = jti;
    }

    public long getUserId() {
        return userId;
    }

    public String getEmail() {
        return email;
    }

    public Role getRole() {
        return role;
    }

    public String getJti() {
        return jti;
    }

    @Override
    public String getName() {
        return String.valueOf(userId);
    }

    public Collection<? extends GrantedAuthority> getAuthorities() {
        return List.of(new SimpleGrantedAuthority(role.authority()));
    }
}
