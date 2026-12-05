package com.dispatch.controller;

import com.dispatch.dto.DispatchTriggerResponse;
import com.dispatch.service.DispatchService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/dispatch")
@Tag(name = "Dispatch", description = "Manual/concurrency-proof transactional dispatch trigger")
public class DispatchController {

    private final DispatchService dispatchService;

    public DispatchController(DispatchService dispatchService) {
        this.dispatchService = dispatchService;
    }

    @PostMapping("/trigger")
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "Execute one atomic sp_dispatch_next transaction (Admin)")
    public ResponseEntity<DispatchTriggerResponse> trigger() {
        return ResponseEntity.ok(dispatchService.triggerDispatch());
    }

    @PostMapping("/reset")
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "Reset incidents and assignments for load testing (Admin)")
    public ResponseEntity<Void> reset() {
        dispatchService.resetDispatchData();
        return ResponseEntity.noContent().build();
    }
}
