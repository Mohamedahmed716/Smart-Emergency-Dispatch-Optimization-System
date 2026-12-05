package com.dispatch.controller;

import com.dispatch.dto.CreateIncidentRequest;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.security.UserPrincipal;
import com.dispatch.service.IncidentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/incidents")
@Tag(name = "Incidents", description = "Emergency incident reporting and tracking")
public class IncidentController {

    private final IncidentService incidentService;

    public IncidentController(IncidentService incidentService) {
        this.incidentService = incidentService;
    }

    @PostMapping
    @PreAuthorize("hasRole('CITIZEN')")
    @Operation(summary = "Report a new emergency incident (Citizen)")
    public ResponseEntity<IncidentResponse> create(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody CreateIncidentRequest request
    ) {
        IncidentResponse created = incidentService.createIncident(principal.getUserId(), request);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/mine")
    @PreAuthorize("hasRole('CITIZEN')")
    @Operation(summary = "List incidents reported by the current citizen")
    public ResponseEntity<PagedResponse<IncidentResponse>> mine(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit
    ) {
        return ResponseEntity.ok(incidentService.getMyIncidents(principal.getUserId(), status, page, limit));
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "List all incidents with severity, status, and priority sorting (Admin)")
    public ResponseEntity<PagedResponse<IncidentResponse>> listAll(
            @RequestParam(required = false) Integer severity,
            @RequestParam(required = false) Integer minSeverity,
            @RequestParam(required = false) Integer maxSeverity,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "priority") String sort,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "50") int limit
    ) {
        return ResponseEntity.ok(
                incidentService.getAllIncidents(severity, minSeverity, maxSeverity, status, sort, page, limit)
        );
    }

    @GetMapping("/{id}")
    @PreAuthorize("isAuthenticated()")
    @Operation(summary = "Get specific incident details (Citizen owner, assigned Operator, or Admin)")
    public ResponseEntity<IncidentResponse> getById(
            @PathVariable long id,
            @AuthenticationPrincipal UserPrincipal principal
    ) {
        return ResponseEntity.ok(incidentService.getIncidentById(id, principal));
    }
}
