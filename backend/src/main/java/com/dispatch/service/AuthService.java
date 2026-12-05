package com.dispatch.service;

import com.dispatch.dto.AuthResponse;
import com.dispatch.dto.LoginRequest;
import com.dispatch.dto.RegisterRequest;
import com.dispatch.dto.UserResponse;
import com.dispatch.exception.ApiException;
import com.dispatch.exception.ConflictException;
import com.dispatch.exception.ForbiddenException;
import com.dispatch.exception.NotFoundException;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.repository.UserRepository;
import com.dispatch.repository.UserRepository.UserRecord;
import com.dispatch.security.JwtService;
import com.dispatch.security.Role;
import com.dispatch.security.TokenBlacklistService;
import com.dispatch.security.UserPrincipal;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Locale;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final OperatorRepository operatorRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final TokenBlacklistService tokenBlacklistService;
    private final RealtimeEventPublisher realtimeEventPublisher;

    public AuthService(
            UserRepository userRepository,
            OperatorRepository operatorRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            TokenBlacklistService tokenBlacklistService,
            RealtimeEventPublisher realtimeEventPublisher
    ) {
        this.userRepository = userRepository;
        this.operatorRepository = operatorRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.tokenBlacklistService = tokenBlacklistService;
        this.realtimeEventPublisher = realtimeEventPublisher;
    }

    /**
     * Registers a new citizen or operator account and returns an authentication token.
     */
    @Transactional
    public AuthResponse register(RegisterRequest request) {
        Role role = Role.fromString(request.role());
        if (role == Role.ADMIN) {
            throw new ForbiddenException("ADMIN_REGISTRATION_FORBIDDEN", "Admin accounts cannot be self-registered");
        }

        String normalizedEmail = request.email().trim().toLowerCase(Locale.ROOT);
        if (userRepository.findByEmail(normalizedEmail).isPresent()) {
            throw new ConflictException("EMAIL_EXISTS", "An account with this email already exists");
        }

        String passwordHash = passwordEncoder.encode(request.password());
        long userId = userRepository.insert(request.name(), normalizedEmail, null, passwordHash, role);
        if (role == Role.OPERATOR) {
            operatorRepository.createForUser(userId, generateBadgeCode(userId));
        }

        UserRecord created = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalStateException("Inserted user could not be reloaded"));
        String token = jwtService.generateToken(created.id(), created.email(), created.role());
        return new AuthResponse(token, toUserResponse(created));
    }

    /**
     * Authenticates a user by email and password and issues a JWT.
     */
    public AuthResponse login(LoginRequest request) {
        String normalizedEmail = request.email().trim().toLowerCase(Locale.ROOT);
        UserRecord user = userRepository.findByEmail(normalizedEmail)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Invalid email or password"));

        if (!passwordEncoder.matches(request.password(), user.passwordHash())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Invalid email or password");
        }

        String token = jwtService.generateToken(user.id(), user.email(), user.role());
        return new AuthResponse(token, toUserResponse(user));
    }
    private String generateBadgeCode(long userId) {
        return String.format("OP-%06d", userId);
    }
    /**
     * Loads the profile of the authenticated user.
     */
    public UserResponse getMe(long userId) {
        UserRecord user = userRepository.findById(userId)
                .orElseThrow(() -> new NotFoundException("USER_NOT_FOUND", "User not found"));
        return toUserResponse(user);
    }

    /**
     * Revokes the current JWT and sets an available operator off_duty.
     */
    public void logout(UserPrincipal principal, Instant tokenExpiry) {
        if (principal == null) {
            return;
        }
        tokenBlacklistService.revoke(principal.getJti(), tokenExpiry);

        if (principal.getRole() == Role.OPERATOR) {
            operatorRepository.findByUserId(principal.getUserId()).ifPresent(op -> {
                if ("available".equals(op.status())) {
                    operatorRepository.updateStatus(principal.getUserId(), "off_duty");
                    operatorRepository.findByUserId(principal.getUserId())
                            .ifPresent(realtimeEventPublisher::publishOperatorStatusUpdated);
                }
            });
        }
    }

    private UserResponse toUserResponse(UserRecord user) {
        return new UserResponse(
                user.id(),
                user.name(),
                user.email(),
                user.role().dbValue(),
                user.createdAt()
        );
    }
}
