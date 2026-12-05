package com.dispatch.controller;

import com.dispatch.dto.StatsResponse;
import com.dispatch.service.StatsService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/stats")
@Tag(name = "Stats", description = "Admin statistics panel backed by SQL views")
public class StatsController {

    private final StatsService statsService;

    public StatsController(StatsService statsService) {
        this.statsService = statsService;
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "Get response times, unit utilization, incident counts, and hourly rate (Admin)")
    public ResponseEntity<StatsResponse> getStats(@RequestParam(defaultValue = "24") int hours) {
        return ResponseEntity.ok(statsService.getStats(hours));
    }
}
