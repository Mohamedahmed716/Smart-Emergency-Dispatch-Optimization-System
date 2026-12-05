package com.dispatch.security;

import com.dispatch.repository.IncidentRepository;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.MessageDeliveryException;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.Optional;

@Component
public class StompAuthChannelInterceptor implements ChannelInterceptor {

    private static final String BEARER_PREFIX = "Bearer ";
    private static final String TOPIC_ADMIN_MAP = "/topic/admin.map";
    private static final String TOPIC_CITIZEN_PREFIX = "/topic/citizen.";
    private static final String TOPIC_OPERATOR_PREFIX = "/topic/operator.";
    private static final String TOPIC_INCIDENT_PREFIX = "/topic/incident.";
    private static final String APP_OPERATOR_LOCATION = "/app/operator.location";

    private final JwtService jwtService;
    private final IncidentRepository incidentRepository;

    public StompAuthChannelInterceptor(JwtService jwtService, IncidentRepository incidentRepository) {
        this.jwtService = jwtService;
        this.incidentRepository = incidentRepository;
    }

    @Override
    public Message<?> preSend(Message<?> message, MessageChannel channel) {
        StompHeaderAccessor accessor = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
        if (accessor == null || accessor.getCommand() == null) {
            return message;
        }

        StompCommand command = accessor.getCommand();
        if (command == StompCommand.CONNECT) {
            UserPrincipal principal = authenticateConnect(accessor);
            accessor.setUser(principal);
            Map<String, Object> sessionAttrs = accessor.getSessionAttributes();
            if (sessionAttrs != null) {
                sessionAttrs.put(JwtHandshakeInterceptor.WS_PRINCIPAL_ATTR, principal);
            }
        } else if (command == StompCommand.SUBSCRIBE) {
            UserPrincipal principal = resolvePrincipal(accessor);
            if (principal == null) {
                throw new MessageDeliveryException(message, "Unauthorized WebSocket subscription");
            }
            accessor.setUser(principal);
            if (!isSubscriptionAuthorized(accessor.getDestination(), principal)) {
                throw new MessageDeliveryException(message, "Forbidden WebSocket subscription");
            }
        } else if (command == StompCommand.SEND) {
            UserPrincipal principal = resolvePrincipal(accessor);
            if (principal == null) {
                throw new MessageDeliveryException(message, "Unauthorized WebSocket send");
            }
            accessor.setUser(principal);
            String destination = accessor.getDestination();
            if (APP_OPERATOR_LOCATION.equals(destination) && principal.getRole() != Role.OPERATOR) {
                throw new MessageDeliveryException(message, "Only operators can publish location updates");
            }
        }

        return message;
    }

    private UserPrincipal authenticateConnect(StompHeaderAccessor accessor) {
        String authHeader = accessor.getFirstNativeHeader("Authorization");
        if (authHeader != null && authHeader.startsWith(BEARER_PREFIX)) {
            String token = authHeader.substring(BEARER_PREFIX.length()).trim();
            Optional<JwtService.ParsedToken> parsed = jwtService.parseAndValidate(token);
            if (parsed.isPresent()) {
                return parsed.get().principal();
            }
            throw new MessageDeliveryException("Unauthorized WebSocket connection");
        }

        Map<String, Object> sessionAttrs = accessor.getSessionAttributes();
        if (sessionAttrs != null && sessionAttrs.get(JwtHandshakeInterceptor.WS_PRINCIPAL_ATTR) instanceof UserPrincipal principal) {
            return principal;
        }
        throw new MessageDeliveryException("Unauthorized WebSocket connection");
    }

    private UserPrincipal resolvePrincipal(StompHeaderAccessor accessor) {
        if (accessor.getUser() instanceof UserPrincipal principal) {
            return principal;
        }
        Map<String, Object> sessionAttrs = accessor.getSessionAttributes();
        if (sessionAttrs != null && sessionAttrs.get(JwtHandshakeInterceptor.WS_PRINCIPAL_ATTR) instanceof UserPrincipal principal) {
            return principal;
        }
        return null;
    }

    private boolean isSubscriptionAuthorized(String destination, UserPrincipal principal) {
        if (destination == null || destination.isBlank()) {
            return false;
        }
        if (TOPIC_ADMIN_MAP.equals(destination)) {
            return principal.getRole() == Role.ADMIN;
        }
        if (destination.startsWith(TOPIC_CITIZEN_PREFIX)) {
            Long id = parseTrailingId(destination, TOPIC_CITIZEN_PREFIX);
            return id != null && (principal.getRole() == Role.ADMIN
                    || (principal.getRole() == Role.CITIZEN && principal.getUserId() == id));
        }
        if (destination.startsWith(TOPIC_OPERATOR_PREFIX)) {
            Long id = parseTrailingId(destination, TOPIC_OPERATOR_PREFIX);
            return id != null && (principal.getRole() == Role.ADMIN
                    || (principal.getRole() == Role.OPERATOR && principal.getUserId() == id));
        }
        if (destination.startsWith(TOPIC_INCIDENT_PREFIX)) {
            Long id = parseTrailingId(destination, TOPIC_INCIDENT_PREFIX);
            return id != null && incidentRepository.canAccessIncident(id, principal.getUserId(), principal.getRole());
        }
        return false;
    }

    private Long parseTrailingId(String destination, String prefix) {
        String raw = destination.substring(prefix.length());
        if (raw.isEmpty()) {
            return null;
        }
        try {
            long id = Long.parseLong(raw);
            return id > 0 ? id : null;
        } catch (NumberFormatException ex) {
            return null;
        }
    }
}
