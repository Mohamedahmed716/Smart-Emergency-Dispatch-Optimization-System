package com.dispatch.websocket;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.WsEvent;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Component;

@Component
public class RealtimeEventPublisher {

    public static final String ADMIN_MAP_TOPIC = "/topic/admin.map";

    private final SimpMessagingTemplate messagingTemplate;

    public RealtimeEventPublisher(SimpMessagingTemplate messagingTemplate) {
        this.messagingTemplate = messagingTemplate;
    }

    public void publishIncidentCreated(IncidentResponse incident) {
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("incident:created", incident));
    }

    public void publishIncidentStatusUpdated(IncidentResponse incident) {
        WsEvent<IncidentResponse> citizenEvent = WsEvent.of("incident:status_updated", incident);
        messagingTemplate.convertAndSend("/topic/citizen." + incident.citizenId(), citizenEvent);
        messagingTemplate.convertAndSend("/topic/incident." + incident.id(), citizenEvent);
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("incident:updated", incident));
    }

    public void publishAssignmentCreated(
            AssignmentResponse assignment,
            IncidentResponse incident,
            OperatorResponse operator
    ) {
        messagingTemplate.convertAndSend(
                "/topic/operator." + assignment.operatorId(),
                WsEvent.of("assignment:created", assignment)
        );
        publishIncidentStatusUpdated(incident);
        publishAssignmentUpdated(assignment);
        if (operator != null) {
            publishOperatorStatusUpdated(operator);
        }
    }

    public void publishAssignmentUpdated(AssignmentResponse assignment) {
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("assignment:updated", assignment));
    }

    public void publishOperatorLocationUpdated(OperatorResponse operator) {
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("operator:location_updated", operator));
    }

    public void publishOperatorStatusUpdated(OperatorResponse operator) {
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("operator:status_updated", operator));
    }
}
