package com.dispatch.websocket;

import com.dispatch.dto.AdminMapBatch;
import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorLocationUpdate;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.WsEvent;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class RealtimeEventPublisher {

    public static final String ADMIN_MAP_TOPIC = "/topic/admin.map";

    private final SimpMessagingTemplate messagingTemplate;
    private final ConcurrentHashMap<Long, IncidentResponse> pendingIncidents = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, OperatorResponse> pendingOperators = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, OperatorLocationUpdate> pendingLocations = new ConcurrentHashMap<>();

    public RealtimeEventPublisher(SimpMessagingTemplate messagingTemplate) {
        this.messagingTemplate = messagingTemplate;
    }

    public void publishIncidentCreated(IncidentResponse incident) {
        pendingIncidents.put(incident.id(), incident);
    }

    public void publishIncidentStatusUpdated(IncidentResponse incident) {
        WsEvent<IncidentResponse> citizenEvent = WsEvent.of("incident:status_updated", incident);
        messagingTemplate.convertAndSend("/topic/citizen." + incident.citizenId(), citizenEvent);
        messagingTemplate.convertAndSend("/topic/incident." + incident.id(), citizenEvent);
        pendingIncidents.put(incident.id(), incident);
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
        if (operator != null) {
            publishOperatorStatusUpdated(operator);
        }
    }

    public void publishAssignmentUpdated(AssignmentResponse assignment) {
    }

    public void publishOperatorLocationUpdated(OperatorLocationUpdate location) {
        pendingLocations.put(location.userId(), location);
    }

    public void publishOperatorStatusUpdated(OperatorResponse operator) {
        pendingOperators.put(operator.userId(), operator);
    }

    public void publishMapReset() {
        pendingIncidents.clear();
        pendingOperators.clear();
        pendingLocations.clear();
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("map:reset", Map.of()));
    }

    @Scheduled(fixedDelayString = "${app.realtime.admin-batch-flush-ms:250}")
    public void flushAdminMapBatch() {
        List<IncidentResponse> incidents = drain(pendingIncidents);
        List<OperatorResponse> operators = drain(pendingOperators);
        List<OperatorLocationUpdate> locations = drain(pendingLocations);

        if (incidents.isEmpty() && operators.isEmpty() && locations.isEmpty()) {
            return;
        }

        AdminMapBatch batch = new AdminMapBatch(incidents, operators, locations);
        messagingTemplate.convertAndSend(ADMIN_MAP_TOPIC, WsEvent.of("map:batch", batch));
    }

    private <T> List<T> drain(ConcurrentHashMap<Long, T> map) {
        if (map.isEmpty()) {
            return List.of();
        }
        List<T> drained = new ArrayList<>();
        for (Map.Entry<Long, T> entry : map.entrySet()) {
            if (map.remove(entry.getKey(), entry.getValue())) {
                drained.add(entry.getValue());
            }
        }
        return drained;
    }
}
