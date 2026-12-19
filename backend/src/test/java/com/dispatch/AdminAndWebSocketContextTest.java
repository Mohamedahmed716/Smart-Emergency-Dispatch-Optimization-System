package com.dispatch;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.UpdateLocationRequest;
import com.dispatch.security.JwtService;
import com.dispatch.security.Role;
import com.dispatch.websocket.OperatorLocationBuffer;
import com.dispatch.websocket.RealtimeEventPublisher;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.converter.MappingJackson2MessageConverter;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;

import java.lang.reflect.Type;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "app.db.init-enabled=false",
        "app.db.seed-enabled=false",
        "app.dispatch.scheduler-enabled=false",
        "spring.datasource.hikari.initialization-fail-timeout=-1",
        "app.realtime.admin-batch-flush-ms=100",
        "app.realtime.location-db-flush-ms=600000"
})
class AdminAndWebSocketContextTest {

    @LocalServerPort
    private int port;

    @Autowired
    private TestRestTemplate restTemplate;

    @Autowired
    private JwtService jwtService;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private RealtimeEventPublisher realtimeEventPublisher;

    @Autowired
    private OperatorLocationBuffer operatorLocationBuffer;

    private WebSocketStompClient stompClient;

    @BeforeEach
    void setup() {
        operatorLocationBuffer.clear();
        stompClient = new WebSocketStompClient(new StandardWebSocketClient());
        MappingJackson2MessageConverter converter = new MappingJackson2MessageConverter();
        converter.setObjectMapper(objectMapper);
        stompClient.setMessageConverter(converter);
    }

    @Test
    void adminAssetsServePubliclyAndApiEndpointsRemainProtected() {
        ResponseEntity<String> indexRes = restTemplate.getForEntity("/admin/index.html", String.class);
        assertThat(indexRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(indexRes.getBody()).contains("Rapid Response Dispatch");

        ResponseEntity<String> cssRes = restTemplate.getForEntity("/admin/styles.css", String.class);
        assertThat(cssRes.getStatusCode()).isEqualTo(HttpStatus.OK);

        ResponseEntity<String> jsRes = restTemplate.getForEntity("/admin/app.js", String.class);
        assertThat(jsRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(jsRes.getBody()).contains("/topic/admin.map");

        ResponseEntity<String> statsNoAuth = restTemplate.getForEntity("/api/stats", String.class);
        assertThat(statsNoAuth.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void stompAuthImmediateAssignmentPushAndBatchedAdminLocationStreamWorkLive() throws Exception {
        String wsUrl = "ws://localhost:" + port + "/ws";

        assertThatThrownBy(() -> stompClient
                .connectAsync(wsUrl, new WebSocketHttpHeaders(), new StompHeaders(), new StompSessionHandlerAdapter() {})
                .get(5, TimeUnit.SECONDS))
                .isInstanceOf(Exception.class);

        String adminToken = jwtService.generateToken(1L, "admin@dispatch.local", Role.ADMIN);
        String citizenToken = jwtService.generateToken(2L, "citizen@dispatch.local", Role.CITIZEN);
        String operatorToken = jwtService.generateToken(3L, "operator@dispatch.local", Role.OPERATOR);

        StompSession forbiddenSession = connectWithToken(wsUrl, citizenToken);
        BlockingQueue<JsonNode> forbiddenEvents = new LinkedBlockingQueue<>();
        forbiddenSession.subscribe("/topic/admin.map", jsonFrameHandler(forbiddenEvents));
        Thread.sleep(300);
        assertThat(forbiddenSession.isConnected()).isFalse();

        StompSession adminSession = connectWithToken(wsUrl, adminToken);
        StompSession operatorSession = connectWithToken(wsUrl, operatorToken);
        StompSession citizenSession = connectWithToken(wsUrl, citizenToken);

        BlockingQueue<JsonNode> adminEvents = new LinkedBlockingQueue<>();
        BlockingQueue<JsonNode> operatorEvents = new LinkedBlockingQueue<>();
        BlockingQueue<JsonNode> citizenEvents = new LinkedBlockingQueue<>();

        adminSession.subscribe("/topic/admin.map", jsonFrameHandler(adminEvents));
        operatorSession.subscribe("/topic/operator.3", jsonFrameHandler(operatorEvents));
        citizenSession.subscribe("/topic/citizen.2", jsonFrameHandler(citizenEvents));
        Thread.sleep(200);

        operatorSession.send("/app/operator.location", new UpdateLocationRequest(new BigDecimal("31.2001"), new BigDecimal("29.9181")));
        operatorSession.send("/app/operator.location", new UpdateLocationRequest(new BigDecimal("31.2009"), new BigDecimal("29.9199")));

        AssignmentResponse.IncidentInfo incInfo = new AssignmentResponse.IncidentInfo(
                100L, 2L, new BigDecimal("31.2050"), new BigDecimal("29.9200"), 5, "Live test", "assigned", Instant.now()
        );
        AssignmentResponse assignment = new AssignmentResponse(
                200L, 100L, 3L, "Alpha Unit", "assigned", Instant.now(), null, null, incInfo
        );
        IncidentResponse incident = new IncidentResponse(
                100L, 2L, new BigDecimal("31.2050"), new BigDecimal("29.9200"), 5, "Live test", "assigned", 50.0,
                Instant.now(), Instant.now(), null, null, null
        );
        OperatorResponse operator = new OperatorResponse(
                3L, "Alpha Unit", "operator@dispatch.local", "on_mission", new BigDecimal("31.2009"), new BigDecimal("29.9199"),
                null, 200L, 100L
        );
        realtimeEventPublisher.publishAssignmentCreated(assignment, incident, operator);

        JsonNode opMsg = operatorEvents.poll(5, TimeUnit.SECONDS);
        assertThat(opMsg).isNotNull();
        assertThat(opMsg.get("event").asText()).isEqualTo("assignment:created");
        assertThat(opMsg.get("data").get("id").asLong()).isEqualTo(200L);

        JsonNode citMsg = citizenEvents.poll(5, TimeUnit.SECONDS);
        assertThat(citMsg).isNotNull();
        assertThat(citMsg.get("event").asText()).isEqualTo("incident:status_updated");
        assertThat(citMsg.get("data").get("status").asText()).isEqualTo("assigned");

        boolean sawIncident = false;
        boolean sawOperator = false;
        boolean sawLatestLoc = false;
        long deadline = System.currentTimeMillis() + 5000;
        while (System.currentTimeMillis() < deadline && (!sawIncident || !sawOperator || !sawLatestLoc)) {
            JsonNode ev = adminEvents.poll(300, TimeUnit.MILLISECONDS);
            if (ev == null || !"map:batch".equals(ev.get("event").asText())) {
                continue;
            }
            JsonNode data = ev.get("data");
            if (data.get("incidents").size() > 0) {
                sawIncident = true;
            }
            if (data.get("operators").size() > 0) {
                sawOperator = true;
            }
            for (JsonNode loc : data.get("locations")) {
                if (loc.get("userId").asLong() == 3L
                        && new BigDecimal("31.2009").compareTo(loc.get("lat").decimalValue()) == 0) {
                    sawLatestLoc = true;
                }
            }
        }

        assertThat(sawIncident).isTrue();
        assertThat(sawOperator).isTrue();
        assertThat(sawLatestLoc).isTrue();

        adminSession.disconnect();
        operatorSession.disconnect();
        citizenSession.disconnect();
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
