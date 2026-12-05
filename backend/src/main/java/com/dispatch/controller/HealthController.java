package com.dispatch.controller;

import com.dispatch.service.StatsService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/health")
@Tag(name = "Health", description = "Server and MySQL liveness check")
public class HealthController {

    private final StatsService statsService;

    public HealthController(StatsService statsService) {
        this.statsService = statsService;
    }

    @GetMapping
    @Operation(summary = "Verify application and MySQL connectivity")
    public ResponseEntity<Map<String, String>> health() {
        if (statsService.isDatabaseUp()) {
            return ResponseEntity.ok(Map.of("status", "ok", "database", "up"));
        }
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                .body(Map.of("status", "error", "database", "down"));
    }
}
