package com.dispatch;

import com.dispatch.dto.AdminMapBatch;
import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorLocationUpdate;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.WsEvent;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.websocket.OperatorLocationBuffer;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.junit.jupiter.api.Test;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class RealtimeLayerTest {

    private record SentMessage(String destination, Object payload) {}

    private static class RecordingMessagingTemplate extends SimpMessagingTemplate {
        final List<SentMessage> sent = new ArrayList<>();

        RecordingMessagingTemplate() {
            super(new MessageChannel() {
                @Override
                public boolean send(Message<?> message, long timeout) {
                    return true;
                }
            });
        }

        @Override
        public void convertAndSend(String destination, Object payload) {
            sent.add(new SentMessage(destination, payload));
        }
    }

    private static class RecordingOperatorRepository extends OperatorRepository {
        final List<Long> singleUpdates = new ArrayList<>();
        final List<List<OperatorLocationUpdate>> batchUpdates = new ArrayList<>();

        RecordingOperatorRepository() {
            super(null);
        }

        @Override
        public void updateLocation(long userId, BigDecimal lat, BigDecimal lng) {
            singleUpdates.add(userId);
        }

        @Override
        public void batchUpdateLocations(List<OperatorLocationUpdate> updates) {
            batchUpdates.add(List.copyOf(updates));
        }
    }

    @Test
    void locationUpdatesDoNotHitDatabaseAndCoalesceIntoSingleBatch() {
        RecordingOperatorRepository repo = new RecordingOperatorRepository();
        RecordingMessagingTemplate template = new RecordingMessagingTemplate();
        RealtimeEventPublisher publisher = new RealtimeEventPublisher(template);
        OperatorLocationBuffer buffer = new OperatorLocationBuffer(repo, publisher);

        for (long opId = 1; opId <= 500; opId++) {
            buffer.record(opId, BigDecimal.valueOf(31.200000), BigDecimal.valueOf(29.910000));
            buffer.record(opId, BigDecimal.valueOf(31.210000), BigDecimal.valueOf(29.920000));
        }

        assertThat(repo.singleUpdates).isEmpty();
        assertThat(repo.batchUpdates).isEmpty();
        assertThat(template.sent).isEmpty();

        OperatorResponse stale = new OperatorResponse(1L, "Op 1", "op1@test.com", "available", null, null, null, null, null);
        OperatorResponse overlaid = buffer.overlay(stale);
        assertThat(overlaid.lat()).isEqualByComparingTo("31.210000");
        assertThat(overlaid.lng()).isEqualByComparingTo("29.920000");

        buffer.flushOne(1L);
        assertThat(repo.singleUpdates).containsExactly(1L);

        buffer.flushToDatabase();
        assertThat(repo.batchUpdates).hasSize(1);
        assertThat(repo.batchUpdates.get(0)).hasSize(499);

        publisher.flushAdminMapBatch();
        assertThat(template.sent).hasSize(1);
        assertThat(template.sent.get(0).destination()).isEqualTo(RealtimeEventPublisher.ADMIN_MAP_TOPIC);
        @SuppressWarnings("unchecked")
        WsEvent<AdminMapBatch> wsEvent = (WsEvent<AdminMapBatch>) template.sent.get(0).payload();
        assertThat(wsEvent.event()).isEqualTo("map:batch");
        assertThat(wsEvent.data().locations()).hasSize(500);
        assertThat(wsEvent.data().locations())
                .allSatisfy(loc -> assertThat(loc.lat()).isEqualByComparingTo("31.210000"));
    }

    @Test
    void assignmentCreatedPushesImmediatelyToOperatorAndCitizenAndBatchesForAdmin() {
        RecordingMessagingTemplate template = new RecordingMessagingTemplate();
        RealtimeEventPublisher publisher = new RealtimeEventPublisher(template);

        AssignmentResponse.IncidentInfo incInfo = new AssignmentResponse.IncidentInfo(
                10L, 20L, new BigDecimal("31.205"), new BigDecimal("29.915"), 5, "Fire", "assigned", Instant.now()
        );
        AssignmentResponse assignment = new AssignmentResponse(
                30L, 10L, 40L, "Unit 40", "assigned", Instant.now(), null, null, incInfo
        );
        IncidentResponse incident = new IncidentResponse(
                10L, 20L, new BigDecimal("31.205"), new BigDecimal("29.915"), 5, "Fire", "assigned", 50.0,
                Instant.now(), Instant.now(), null, null, null
        );
        OperatorResponse operator = new OperatorResponse(
                40L, "Unit 40", "u40@test.com", "on_mission", new BigDecimal("31.201"), new BigDecimal("29.911"),
                null, 30L, 10L
        );

        publisher.publishAssignmentCreated(assignment, incident, operator);

        assertThat(template.sent).extracting(SentMessage::destination)
                .containsExactly("/topic/operator.40", "/topic/citizen.20", "/topic/incident.10");

        publisher.flushAdminMapBatch();
        assertThat(template.sent).hasSize(4);
        assertThat(template.sent.get(3).destination()).isEqualTo(RealtimeEventPublisher.ADMIN_MAP_TOPIC);
        @SuppressWarnings("unchecked")
        WsEvent<AdminMapBatch> wsEvent = (WsEvent<AdminMapBatch>) template.sent.get(3).payload();
        assertThat(wsEvent.data().incidents()).hasSize(1);
        assertThat(wsEvent.data().operators()).hasSize(1);
    }
}
