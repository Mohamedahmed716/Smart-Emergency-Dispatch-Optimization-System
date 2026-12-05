package com.dispatch.service;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.exception.ConflictException;
import com.dispatch.exception.ForbiddenException;
import com.dispatch.exception.NotFoundException;
import com.dispatch.repository.AssignmentRepository;
import com.dispatch.repository.IncidentRepository;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.security.Role;
import com.dispatch.security.UserPrincipal;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.List;
import java.util.Optional;
import java.util.Set;

@Service
public class AssignmentService {

    private static final Set<String> ALLOWED_STATUSES = Set.of("assigned", "arrived", "resolved");

    private final AssignmentRepository assignmentRepository;
    private final IncidentRepository incidentRepository;
    private final OperatorRepository operatorRepository;
    private final DispatchService dispatchService;
    private final RealtimeEventPublisher realtimeEventPublisher;
    private final TransactionTemplate transactionTemplate;

    public AssignmentService(
            AssignmentRepository assignmentRepository,
            IncidentRepository incidentRepository,
            OperatorRepository operatorRepository,
            DispatchService dispatchService,
            RealtimeEventPublisher realtimeEventPublisher,
            TransactionTemplate transactionTemplate
    ) {
        this.assignmentRepository = assignmentRepository;
        this.incidentRepository = incidentRepository;
        this.operatorRepository = operatorRepository;
        this.dispatchService = dispatchService;
        this.realtimeEventPublisher = realtimeEventPublisher;
        this.transactionTemplate = transactionTemplate;
    }

    /**
     * Returns the operator's currently active (assigned or arrived) assignment, if any.
     */
    public Optional<AssignmentResponse> getActiveForOperator(long operatorId) {
        return assignmentRepository.findActiveByOperatorId(operatorId);
    }

    /**
     * Lists the operator's assignment history.
     */
    public PagedResponse<AssignmentResponse> getMyHistory(long operatorId, String status, int page, int limit) {
        List<String> statuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 100);
        return assignmentRepository.findByOperatorId(operatorId, statuses, validPage, validLimit);
    }

    /**
     * Transitions an assignment from assigned to arrived inside a transaction and publishes real-time updates.
     */
    public AssignmentResponse markArrived(long assignmentId, long operatorId) {
        AssignmentResponse existing = findAssignmentOrThrow(assignmentId);
        verifyOwnership(existing, operatorId);

        if (!"assigned".equals(existing.status())) {
            throw new ConflictException(
                    "INVALID_ASSIGNMENT_STATE",
                    "Assignment must be in 'assigned' status to mark arrived (current: " + existing.status() + ")"
            );
        }

        transactionTemplate.executeWithoutResult(status -> {
            int updated = assignmentRepository.markArrived(assignmentId, existing.incidentId());
            if (updated == 0) {
                throw new ConflictException("INVALID_ASSIGNMENT_STATE", "Assignment state changed concurrently");
            }
        });

        AssignmentResponse updatedAssignment = findAssignmentOrThrow(assignmentId);
        IncidentResponse updatedIncident = incidentRepository.findById(existing.incidentId()).orElse(null);

        realtimeEventPublisher.publishAssignmentUpdated(updatedAssignment);
        if (updatedIncident != null) {
            realtimeEventPublisher.publishIncidentStatusUpdated(updatedIncident);
        }
        return updatedAssignment;
    }

    /**
     * Transitions an arrived assignment to resolved, frees the operator, and triggers dispatch for waiting incidents.
     */
    public AssignmentResponse markResolved(long assignmentId, long operatorId) {
        AssignmentResponse existing = findAssignmentOrThrow(assignmentId);
        verifyOwnership(existing, operatorId);

        if (!"arrived".equals(existing.status())) {
            throw new ConflictException(
                    "INVALID_ASSIGNMENT_STATE",
                    "Assignment must be in 'arrived' status to mark resolved (current: " + existing.status() + ")"
            );
        }

        transactionTemplate.executeWithoutResult(status -> {
            int updated = assignmentRepository.markResolved(assignmentId, existing.incidentId(), operatorId);
            if (updated == 0) {
                throw new ConflictException("INVALID_ASSIGNMENT_STATE", "Assignment state changed concurrently");
            }
        });

        AssignmentResponse updatedAssignment = findAssignmentOrThrow(assignmentId);
        IncidentResponse updatedIncident = incidentRepository.findById(existing.incidentId()).orElse(null);
        OperatorResponse updatedOperator = operatorRepository.findByUserId(operatorId).orElse(null);

        realtimeEventPublisher.publishAssignmentUpdated(updatedAssignment);
        if (updatedIncident != null) {
            realtimeEventPublisher.publishIncidentStatusUpdated(updatedIncident);
        }
        if (updatedOperator != null) {
            realtimeEventPublisher.publishOperatorStatusUpdated(updatedOperator);
        }

        dispatchService.dispatchOne();
        return updatedAssignment;
    }

    /**
     * Lists all assignments with optional filters (Admin).
     */
    public PagedResponse<AssignmentResponse> getAll(
            String status,
            Long operatorId,
            Long incidentId,
            int page,
            int limit
    ) {
        List<String> statuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 200);
        return assignmentRepository.findFiltered(statuses, operatorId, incidentId, validPage, validLimit);
    }

    /**
     * Retrieves a specific assignment for an admin or the assigned operator.
     */
    public AssignmentResponse getById(long assignmentId, UserPrincipal principal) {
        AssignmentResponse assignment = findAssignmentOrThrow(assignmentId);
        if (principal.getRole() != Role.ADMIN && assignment.operatorId() != principal.getUserId()) {
            throw new ForbiddenException("ASSIGNMENT_FORBIDDEN", "You do not have permission to view this assignment");
        }
        return assignment;
    }

    private AssignmentResponse findAssignmentOrThrow(long assignmentId) {
        return assignmentRepository.findById(assignmentId)
                .orElseThrow(() -> new NotFoundException("ASSIGNMENT_NOT_FOUND", "Assignment not found"));
    }

    private void verifyOwnership(AssignmentResponse assignment, long operatorId) {
        if (assignment.operatorId() != operatorId) {
            throw new ForbiddenException("ASSIGNMENT_FORBIDDEN", "You do not own this assignment");
        }
    }
}
