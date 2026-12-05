package com.dispatch;

import com.dispatch.dto.AuthResponse;
import com.dispatch.dto.LoginRequest;
import com.dispatch.dto.RegisterRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.MySQLContainer;

import java.util.Map;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
public abstract class AbstractMySqlIntegrationTest {

    static final MySQLContainer<?> MYSQL = new MySQLContainer<>("mysql:8.0")
            .withDatabaseName("dispatch_db")
            .withUsername("dispatch_user")
            .withPassword("dispatch_pass")
            .withCommand("--log-bin-trust-function-creators=1");

    static {
        MYSQL.start();
    }

    @DynamicPropertySource
    static void configureProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () ->
                MYSQL.getJdbcUrl() + "?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC");
        registry.add("spring.datasource.username", MYSQL::getUsername);
        registry.add("spring.datasource.password", MYSQL::getPassword);
        registry.add("app.dispatch.scheduler-enabled", () -> "false");
    }

    @LocalServerPort
    protected int port;

    @Autowired
    protected TestRestTemplate restTemplate;

    @Autowired
    protected JdbcTemplate jdbcTemplate;

    protected void resetNonAdminData() {
        jdbcTemplate.execute("DELETE FROM assignments");
        jdbcTemplate.execute("DELETE FROM incidents");
        jdbcTemplate.execute("DELETE FROM operators");
        jdbcTemplate.execute("DELETE FROM users WHERE email <> 'admin@dispatch.local'");
    }

    protected String loginAsAdmin() {
        ResponseEntity<AuthResponse> res = restTemplate.postForEntity(
                "/api/auth/login",
                new LoginRequest("admin@dispatch.local", "Admin123!"),
                AuthResponse.class
        );
        return res.getBody().token();
    }

    protected AuthResponse registerUser(String name, String email, String password, String role) {
        ResponseEntity<AuthResponse> res = restTemplate.postForEntity(
                "/api/auth/register",
                new RegisterRequest(name, email, password, role),
                AuthResponse.class
        );
        return res.getBody();
    }

    protected HttpHeaders bearerHeaders(String token) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(token);
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }

    protected <T> ResponseEntity<T> exchangeJson(
            String path,
            HttpMethod method,
            String token,
            Object body,
            Class<T> responseType
    ) {
        HttpEntity<?> entity = body != null
                ? new HttpEntity<>(body, bearerHeaders(token))
                : new HttpEntity<>(bearerHeaders(token));
        return restTemplate.exchange(path, method, entity, responseType);
    }

    protected void setOperatorLocationAndAvailable(String opToken, double lat, double lng) {
        exchangeJson(
                "/api/operators/me/location",
                HttpMethod.PATCH,
                opToken,
                Map.of("lat", lat, "lng", lng),
                Void.class
        );
        exchangeJson(
                "/api/operators/me/status",
                HttpMethod.PATCH,
                opToken,
                Map.of("status", "available"),
                String.class
        );
    }
}
