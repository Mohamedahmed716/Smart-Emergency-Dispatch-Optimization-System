package com.dispatch.controller;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.security.UserPrincipal;
import com.dispatch.service.AssignmentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/assignments")
@Tag(name = "Assignments", description = "Operator mission lifecycle and admin assignment tracking")
public class AssignmentController {

    private final AssignmentService assignmentService;

    public AssignmentController(AssignmentService assignmentService) {
        this.assignmentService = assignmentService;
    }

    @GetMapping("/active")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Get operator's current active assignment (204 if idle)")
    public ResponseEntity<AssignmentResponse> active(@AuthenticationPrincipal UserPrincipal principal) {
        return assignmentService.getActiveForOperator(principal.getUserId())
                .map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.noContent().build());
    }

    @GetMapping("/mine")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "List current operator's assignment history")
    public ResponseEntity<PagedResponse<AssignmentResponse>> mine(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit
    ) {
        return ResponseEntity.ok(assignmentService.getMyHistory(principal.getUserId(), status, page, limit));
    }

    @PatchMapping("/{id}/arrive")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Mark active assignment as arrived")
    public ResponseEntity<AssignmentResponse> arrive(
            @PathVariable long id,
            @AuthenticationPrincipal UserPrincipal principal
    ) {
        return ResponseEntity.ok(assignmentService.markArrived(id, principal.getUserId()));
    }

    @PatchMapping("/{id}/resolve")
    @PreAuthorize("hasRole('OPERATOR')")
    @Operation(summary = "Mark arrived assignment as resolved, freeing operator and triggering dispatch")
    public ResponseEntity<AssignmentResponse> resolve(
            @PathVariable long id,
            @AuthenticationPrincipal UserPrincipal principal
    ) {
        return ResponseEntity.ok(assignmentService.markResolved(id, principal.getUserId()));
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    @Operation(summary = "List all assignments (Admin)")
    public ResponseEntity<PagedResponse<AssignmentResponse>> listAll(
            @RequestParam(required = false) String status,
            @RequestParam(required = false, name = "operator_id") Long operatorId,
            @RequestParam(required = false, name = "incident_id") Long incidentId,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "50") int limit
    ) {
        return ResponseEntity.ok(assignmentService.getAll(status, operatorId, incidentId, page, limit));
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAnyRole('OPERATOR', 'ADMIN')")
    @Operation(summary = "Get assignment by ID (owning Operator or Admin)")
    public ResponseEntity<AssignmentResponse> getById(
            @PathVariable long id,
            @AuthenticationPrincipal UserPrincipal principal
    ) {
        return ResponseEntity.ok(assignmentService.getById(id, principal));
    }
}
