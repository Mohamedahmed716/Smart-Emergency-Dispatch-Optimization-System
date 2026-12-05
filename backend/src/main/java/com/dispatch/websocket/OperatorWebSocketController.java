package com.dispatch.websocket;

import com.dispatch.dto.UpdateLocationRequest;
import com.dispatch.security.Role;
import com.dispatch.security.UserPrincipal;
import com.dispatch.service.OperatorService;
import jakarta.validation.Valid;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.stereotype.Controller;

import java.security.Principal;

@Controller
public class OperatorWebSocketController {

    private final OperatorService operatorService;

    public OperatorWebSocketController(OperatorService operatorService) {
        this.operatorService = operatorService;
    }

    @MessageMapping("/operator.location")
    public void updateLocation(@Valid @Payload UpdateLocationRequest request, Principal principal) {
        if (!(principal instanceof UserPrincipal userPrincipal) || userPrincipal.getRole() != Role.OPERATOR) {
            return;
        }
        operatorService.updateLocation(userPrincipal.getUserId(), request);
    }
}
