package com.dispatch;

import com.dispatch.dto.AuthResponse;
import com.dispatch.dto.CreateIncidentRequest;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.UpdateLocationRequest;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.converter.MappingJackson2MessageConverter;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;

import java.lang.reflect.Type;
import java.math.BigDecimal;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class WebSocketIntegrationTest extends AbstractMySqlIntegrationTest {

    @Autowired
    private ObjectMapper objectMapper;

    private WebSocketStompClient stompClient;

    @BeforeEach
    void setup() {
        resetNonAdminData();
        stompClient = new WebSocketStompClient(new StandardWebSocketClient());
        MappingJackson2MessageConverter converter = new MappingJackson2MessageConverter();
        converter.setObjectMapper(objectMapper);
        stompClient.setMessageConverter(converter);
    }

    @Test
    void unauthenticatedConnectRejectedAndAuthorizedChannelsReceiveRealtimeEvents() throws Exception {
        String wsUrl = "ws://localhost:" + port + "/ws";

        assertThatThrownBy(() -> stompClient
                .connectAsync(wsUrl, new WebSocketHttpHeaders(), new StompHeaders(), new StompSessionHandlerAdapter() {})
                .get(5, TimeUnit.SECONDS))
                .isInstanceOf(Exception.class);

        String adminToken = loginAsAdmin();
        AuthResponse citizen = registerUser("WS Citizen", "wscitizen@test.com", "Pass123!", "citizen");
        AuthResponse operator = registerUser("WS Operator", "wsop@test.com", "Pass123!", "operator");

        StompSession adminSession = connectWithToken(wsUrl, adminToken);
        StompSession citizenSession = connectWithToken(wsUrl, citizen.token());
        StompSession operatorSession = connectWithToken(wsUrl, operator.token());

        BlockingQueue<JsonNode> adminEvents = new LinkedBlockingQueue<>();
        BlockingQueue<JsonNode> citizenEvents = new LinkedBlockingQueue<>();
        BlockingQueue<JsonNode> operatorEvents = new LinkedBlockingQueue<>();

        adminSession.subscribe("/topic/admin.map", jsonFrameHandler(adminEvents));
        citizenSession.subscribe("/topic/citizen." + citizen.user().id(), jsonFrameHandler(citizenEvents));
        operatorSession.subscribe("/topic/operator." + operator.user().id(), jsonFrameHandler(operatorEvents));

        StompSession unauthorizedSession = connectWithToken(wsUrl, citizen.token());
        BlockingQueue<JsonNode> forbiddenQueue = new LinkedBlockingQueue<>();
        unauthorizedSession.subscribe("/topic/admin.map", jsonFrameHandler(forbiddenQueue));
        Thread.sleep(300);
        assertThat(unauthorizedSession.isConnected()).isFalse();
        assertThat(forbiddenQueue).isEmpty();

        setOperatorLocationAndAvailable(operator.token(), 31.2001, 29.9187);

        ResponseEntity<IncidentResponse> incRes = exchangeJson(
                "/api/incidents",
                HttpMethod.POST,
                citizen.token(),
                new CreateIncidentRequest(new BigDecimal("31.2005"), new BigDecimal("29.9190"), 5, "WS emergency test"),
                IncidentResponse.class
        );
        assertThat(incRes.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        long assignmentId = incRes.getBody().assignment().assignmentId();

        JsonNode opMsg = operatorEvents.poll(5, TimeUnit.SECONDS);
        assertThat(opMsg).isNotNull();
        assertThat(opMsg.get("event").asText()).isEqualTo("assignment:created");
        assertThat(opMsg.get("data").get("id").asLong()).isEqualTo(assignmentId);

        JsonNode citAssigned = citizenEvents.poll(5, TimeUnit.SECONDS);
        assertThat(citAssigned).isNotNull();
        assertThat(citAssigned.get("event").asText()).isEqualTo("incident:status_updated");
        assertThat(citAssigned.get("data").get("status").asText()).isEqualTo("assigned");

        operatorSession.send("/app/operator.location", new UpdateLocationRequest(new BigDecimal("31.2003"), new BigDecimal("29.9189")));

        boolean sawLocationUpdate = false;
        boolean sawIncidentCreated = false;
        boolean sawAssignmentUpdated = false;
        long deadline = System.currentTimeMillis() + 5000;
        while (System.currentTimeMillis() < deadline && (!sawLocationUpdate || !sawIncidentCreated || !sawAssignmentUpdated)) {
            JsonNode ev = adminEvents.poll(500, TimeUnit.MILLISECONDS);
            if (ev == null) {
                continue;
            }
            String type = ev.get("event").asText();
            if ("operator:location_updated".equals(type)) sawLocationUpdate = true;
            if ("incident:created".equals(type)) sawIncidentCreated = true;
            if ("assignment:updated".equals(type)) sawAssignmentUpdated = true;
        }
        assertThat(sawIncidentCreated).isTrue();
        assertThat(sawAssignmentUpdated).isTrue();
        assertThat(sawLocationUpdate).isTrue();

        exchangeJson("/api/assignments/" + assignmentId + "/arrive", HttpMethod.PATCH, operator.token(), null, String.class);
        JsonNode citArrived = citizenEvents.poll(5, TimeUnit.SECONDS);
        assertThat(citArrived).isNotNull();
        assertThat(citArrived.get("data").get("status").asText()).isEqualTo("arrived");

        exchangeJson("/api/assignments/" + assignmentId + "/resolve", HttpMethod.PATCH, operator.token(), null, String.class);
        JsonNode citResolved = citizenEvents.poll(5, TimeUnit.SECONDS);
        assertThat(citResolved).isNotNull();
        assertThat(citResolved.get("data").get("status").asText()).isEqualTo("resolved");

        adminSession.disconnect();
        citizenSession.disconnect();
        operatorSession.disconnect();
    }

    private StompSession connectWithToken(String wsUrl, String token) throws Exception {
        StompHeaders connectHeaders = new StompHeaders();
        connectHeaders.add("Authorization", "Bearer " + token);
        return stompClient
                .connectAsync(wsUrl, new WebSocketHttpHeaders(), connectHeaders, new StompSessionHandlerAdapter() {})
                .get(5, TimeUnit.SECONDS);
    }

    private StompFrameHandler jsonFrameHandler(BlockingQueue<JsonNode> queue) {
        return new StompFrameHandler() {
            @Override
            public Type getPayloadType(StompHeaders headers) {
                return JsonNode.class;
            }

            @Override
            public void handleFrame(StompHeaders headers, Object payload) {
                if (payload instanceof JsonNode node) {
                    queue.offer(node);
                }
            }
        };
    }
}
