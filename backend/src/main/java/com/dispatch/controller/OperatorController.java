package com.dispatch.controller;

import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.dto.UpdateLocationRequest;
import com.dispatch.dto.UpdateOperatorStatusRequest;
import com.dispatch.security.UserPrincipal;
import com.dispatch.service.OperatorService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/operators")
@Tag(name = "Operators", description = "Rapid response operator duty status and GPS updates")
public class OperatorController {

    private final OperatorService operatorService;

    public OperatorController(OperatorService operatorService) {
        this.operatorService = operatorService;
    }

    @GetMapping("/me")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Get current operator's duty status and last known location")
    public ResponseEntity<OperatorResponse> me(@AuthenticationPrincipal UserPrincipal principal) {
        return ResponseEntity.ok(operatorService.getOperator(principal.getUserId()));
    }

    @PatchMapping("/me/status")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Toggle operator duty status (available | off_duty; 409 if busy)")
    public ResponseEntity<OperatorResponse> updateStatus(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody UpdateOperatorStatusRequest request
    ) {
        return ResponseEntity.ok(operatorService.updateStatus(principal.getUserId(), request));
    }

    @PatchMapping("/me/location")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Update operator GPS coordinates (REST primary & load-test endpoint)")
    public ResponseEntity<Void> updateLocation(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody UpdateLocationRequest request
    ) {
        operatorService.updateLocation(principal.getUserId(), request);
        return ResponseEntity.noContent().build();
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "List all operators for the Admin map")
    public ResponseEntity<PagedResponse<OperatorResponse>> listAll(
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "50") int limit
    ) {
        return ResponseEntity.ok(operatorService.getAllOperators(status, page, limit));
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "Get specific operator details and active assignment (Admin)")
    public ResponseEntity<OperatorResponse> getById(@PathVariable long id) {
        return ResponseEntity.ok(operatorService.getOperator(id));
    }
}
