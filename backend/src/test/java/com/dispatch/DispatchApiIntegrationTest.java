package com.dispatch;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.AuthResponse;
import com.dispatch.dto.CreateIncidentRequest;
import com.dispatch.dto.DispatchTriggerResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.dto.RegisterRequest;
import com.dispatch.dto.StatsResponse;
import com.dispatch.dto.UserResponse;
import com.dispatch.repository.StatsRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.assertj.core.api.Assertions.assertThat;

class DispatchApiIntegrationTest extends AbstractMySqlIntegrationTest {

    @Autowired
    private StatsRepository statsRepository;

    @BeforeEach
    void setup() {
        resetNonAdminData();
    }

    @Test
    void authLifecycleAndAdminRegistrationBlocked() {
        ResponseEntity<Map> adminReg = restTemplate.postForEntity(
                "/api/auth/register",
                new RegisterRequest("Bad Admin", "badadmin@test.com", "Secret123", "admin"),
                Map.class
        );
        assertThat(adminReg.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        AuthResponse citizen = registerUser("Ali Citizen", "ali@test.com", "Pass123!", "citizen");
        assertThat(citizen.token()).isNotBlank();
        assertThat(citizen.user().role()).isEqualTo("citizen");

        ResponseEntity<UserResponse> meRes = exchangeJson("/api/auth/me", HttpMethod.GET, citizen.token(), null, UserResponse.class);
        assertThat(meRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(meRes.getBody().email()).isEqualTo("ali@test.com");

        ResponseEntity<Void> logoutRes = exchangeJson("/api/auth/logout", HttpMethod.POST, citizen.token(), null, Void.class);
        assertThat(logoutRes.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);

        ResponseEntity<Map> afterLogout = exchangeJson("/api/auth/me", HttpMethod.GET, citizen.token(), null, Map.class);
        assertThat(afterLogout.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void endToEndDispatchLifecycleAndStateMachineGuards() {
        String adminToken = loginAsAdmin();
        AuthResponse opNear = registerUser("Unit Near", "op.near@test.com", "Pass123!", "operator");
        AuthResponse opFar = registerUser("Unit Far", "op.far@test.com", "Pass123!", "operator");
        AuthResponse citizen = registerUser("Sara Citizen", "sara@test.com", "Pass123!", "citizen");

        setOperatorLocationAndAvailable(opNear.token(), 31.2156, 29.9420);
        setOperatorLocationAndAvailable(opFar.token(), 31.2890, 30.0060);

        ResponseEntity<OperatorResponse> opMe = exchangeJson("/api/operators/me", HttpMethod.GET, opNear.token(), null, OperatorResponse.class);
        assertThat(opMe.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(opMe.getBody().status()).isEqualTo("available");

        ResponseEntity<IncidentResponse> incRes = exchangeJson(
                "/api/incidents",
                HttpMethod.POST,
                citizen.token(),
                new CreateIncidentRequest(new BigDecimal("31.2160"), new BigDecimal("29.9430"), 4, "Multi-car collision"),
                IncidentResponse.class
        );
        assertThat(incRes.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        IncidentResponse incident = incRes.getBody();
        assertThat(incident).isNotNull();
        assertThat(incident.status()).isEqualTo("assigned");
        assertThat(incident.assignment()).isNotNull();
        assertThat(incident.assignment().operatorId()).isEqualTo(opNear.user().id());

        long assignmentId = incident.assignment().assignmentId();

        ResponseEntity<Map> offDutyBusy = exchangeJson(
                "/api/operators/me/status",
                HttpMethod.PATCH,
                opNear.token(),
                Map.of("status", "off_duty"),
                Map.class
        );
        assertThat(offDutyBusy.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);

        ResponseEntity<AssignmentResponse> activeRes = exchangeJson(
                "/api/assignments/active",
                HttpMethod.GET,
                opNear.token(),
                null,
                AssignmentResponse.class
        );
        assertThat(activeRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(activeRes.getBody().id()).isEqualTo(assignmentId);

        ResponseEntity<Map> prematureResolve = exchangeJson(
                "/api/assignments/" + assignmentId + "/resolve",
                HttpMethod.PATCH,
                opNear.token(),
                null,
                Map.class
        );
        assertThat(prematureResolve.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);

        ResponseEntity<AssignmentResponse> arriveRes = exchangeJson(
                "/api/assignments/" + assignmentId + "/arrive",
                HttpMethod.PATCH,
                opNear.token(),
                null,
                AssignmentResponse.class
        );
        assertThat(arriveRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(arriveRes.getBody().status()).isEqualTo("arrived");

        ResponseEntity<AssignmentResponse> resolveRes = exchangeJson(
                "/api/assignments/" + assignmentId + "/resolve",
                HttpMethod.PATCH,
                opNear.token(),
                null,
                AssignmentResponse.class
        );
        assertThat(resolveRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resolveRes.getBody().status()).isEqualTo("resolved");

        ResponseEntity<OperatorResponse> opAfter = exchangeJson("/api/operators/me", HttpMethod.GET, opNear.token(), null, OperatorResponse.class);
        assertThat(opAfter.getBody().status()).isEqualTo("available");

        ResponseEntity<PagedResponse<IncidentResponse>> mineRes = restTemplate.exchange(
                "/api/incidents/mine",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(citizen.token())),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(mineRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(mineRes.getBody().items()).hasSize(1);
        assertThat(mineRes.getBody().items().get(0).status()).isEqualTo("resolved");

        ResponseEntity<StatsResponse> statsRes = exchangeJson("/api/stats?hours=24", HttpMethod.GET, adminToken, null, StatsResponse.class);
        assertThat(statsRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(statsRes.getBody().incidents().resolved()).isEqualTo(1L);
        assertThat(statsRes.getBody().unitUtilization().available()).isEqualTo(2L);
        assertThat(statsRes.getBody().responseTimeSeconds().avg()).isGreaterThanOrEqualTo(0.0);

        ResponseEntity<Map> healthRes = restTemplate.getForEntity("/api/health", Map.class);
        assertThat(healthRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(healthRes.getBody()).containsEntry("status", "ok").containsEntry("database", "up");

        ResponseEntity<String> openApiRes = restTemplate.getForEntity("/api/docs/openapi", String.class);
        assertThat(openApiRes.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(openApiRes.getBody()).contains("/api/incidents");
    }

    @Test
    void priorityAgingSelectsHigherEffectivePriorityFirst() {
        String adminToken = loginAsAdmin();
        AuthResponse citizen = registerUser("Priority Citizen", "prio@test.com", "Pass123!", "citizen");
        AuthResponse operator = registerUser("Unit Prio", "op.prio@test.com", "Pass123!", "operator");

        ResponseEntity<IncidentResponse> lowInc = exchangeJson(
                "/api/incidents",
                HttpMethod.POST,
                citizen.token(),
                new CreateIncidentRequest(new BigDecimal("31.2001"), new BigDecimal("29.9187"), 1, "Old low severity"),
                IncidentResponse.class
        );
        long oldId = lowInc.getBody().id();
        jdbcTemplate.update(
                "UPDATE incidents SET created_at = DATE_SUB(NOW(3), INTERVAL 60 MINUTE) WHERE id = ?",
                oldId
        );

        ResponseEntity<IncidentResponse> highNew = exchangeJson(
                "/api/incidents",
                HttpMethod.POST,
                citizen.token(),
                new CreateIncidentRequest(new BigDecimal("31.2001"), new BigDecimal("29.9187"), 5, "Fresh high severity"),
                IncidentResponse.class
        );
        assertThat(highNew.getBody().status()).isEqualTo("pending");

        setOperatorLocationAndAvailable(operator.token(), 31.2002, 29.9188);

        ResponseEntity<AssignmentResponse> active = exchangeJson(
                "/api/assignments/active",
                HttpMethod.GET,
                operator.token(),
                null,
                AssignmentResponse.class
        );
        assertThat(active.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(active.getBody().incidentId()).isEqualTo(oldId);

        ResponseEntity<PagedResponse<IncidentResponse>> sev5 = restTemplate.exchange(
                "/api/incidents?severity=5",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(adminToken)),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(sev5.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(sev5.getBody().total()).isEqualTo(1L);
    }

    @Test
    void concurrencyProof60SimultaneousDispatchTriggersProduceZeroDoubleAssignments() throws Exception {
        String adminToken = loginAsAdmin();
        AuthResponse citizen = registerUser("Load Citizen", "loadcit@test.com", "Pass123!", "citizen");

        int operatorCount = 15;
        int incidentCount = 25;
        int concurrentRequests = 60;

        for (int i = 0; i < incidentCount; i++) {
            double lat = 31.19 + (i * 0.001);
            double lng = 29.91 + (i * 0.001);
            ResponseEntity<IncidentResponse> res = exchangeJson(
                    "/api/incidents",
                    HttpMethod.POST,
                    citizen.token(),
                    new CreateIncidentRequest(BigDecimal.valueOf(lat), BigDecimal.valueOf(lng), (i % 5) + 1, "Concurrent incident " + i),
                    IncidentResponse.class
            );
            assertThat(res.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        }

        for (int i = 0; i < operatorCount; i++) {
            AuthResponse op = registerUser("Op " + i, "op" + i + "@test.com", "Pass123!", "operator");
            double lat = 31.195 + (i * 0.001);
            double lng = 29.915 + (i * 0.001);
            jdbcTemplate.update(
                    "UPDATE operators SET status = 'available', latitude = ?, longitude = ? WHERE user_id = ?",
                    BigDecimal.valueOf(lat),
                    BigDecimal.valueOf(lng),
                    op.user().id()
            );
        }

        ExecutorService pool = Executors.newFixedThreadPool(concurrentRequests);
        CountDownLatch ready = new CountDownLatch(concurrentRequests);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<ResponseEntity<DispatchTriggerResponse>>> futures = new ArrayList<>();

        for (int i = 0; i < concurrentRequests; i++) {
            Callable<ResponseEntity<DispatchTriggerResponse>> task = () -> {
                ready.countDown();
                go.await();
                return exchangeJson(
                        "/api/dispatch/trigger",
                        HttpMethod.POST,
                        adminToken,
                        null,
                        DispatchTriggerResponse.class
                );
            };
            futures.add(pool.submit(task));
        }

        ready.await();
        go.countDown();

        int successDispatches = 0;
        for (Future<ResponseEntity<DispatchTriggerResponse>> future : futures) {
            ResponseEntity<DispatchTriggerResponse> res = future.get();
            assertThat(res.getStatusCode()).isEqualTo(HttpStatus.OK);
            if (res.getBody() != null && res.getBody().dispatched()) {
                successDispatches++;
            }
        }
        pool.shutdown();

        Long activeAssignments = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM assignments WHERE status IN ('assigned', 'arrived')",
                Long.class
        );
        StatsRepository.DoubleAssignmentCheck check = statsRepository.getDoubleAssignmentCheck();

        assertThat(activeAssignments).isEqualTo(operatorCount);
        assertThat(successDispatches).isEqualTo(operatorCount);
        assertThat(check.doubleAssignedOperators()).isZero();
        assertThat(check.doubleAssignedIncidents()).isZero();
    }
}
