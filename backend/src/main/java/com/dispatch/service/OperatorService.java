package com.dispatch.service;

import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.dto.UpdateLocationRequest;
import com.dispatch.dto.UpdateOperatorStatusRequest;
import com.dispatch.exception.BadRequestException;
import com.dispatch.exception.ConflictException;
import com.dispatch.exception.NotFoundException;
import com.dispatch.repository.IncidentRepository;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
public class OperatorService {

    private static final Set<String> ALLOWED_STATUSES = Set.of("off_duty", "available", "busy");

    private final OperatorRepository operatorRepository;
    private final IncidentRepository incidentRepository;
    private final DispatchService dispatchService;
    private final RealtimeEventPublisher realtimeEventPublisher;

    public OperatorService(
            OperatorRepository operatorRepository,
            IncidentRepository incidentRepository,
            DispatchService dispatchService,
            RealtimeEventPublisher realtimeEventPublisher
    ) {
        this.operatorRepository = operatorRepository;
        this.incidentRepository = incidentRepository;
        this.dispatchService = dispatchService;
        this.realtimeEventPublisher = realtimeEventPublisher;
    }

    /**
     * Retrieves an operator profile and active mission metadata by user ID.
     */
    public OperatorResponse getOperator(long userId) {
        return operatorRepository.findByUserId(userId)
                .orElseThrow(() -> new NotFoundException("OPERATOR_NOT_FOUND", "Operator not found"));
    }

    /**
     * Toggles an operator between available (on duty) and off_duty, rejecting changes while busy.
     */
    public OperatorResponse updateStatus(long userId, UpdateOperatorStatusRequest request) {
        OperatorResponse current = getOperator(userId);
        String targetStatus = normalizeTargetStatus(request.status());

        if ("busy".equals(current.status()) || current.activeAssignmentId() != null) {
            throw new ConflictException("OPERATOR_BUSY", "Cannot change duty status while assigned to an active incident");
        }

        if (!targetStatus.equals(current.status())) {
            operatorRepository.updateStatus(userId, targetStatus);
            OperatorResponse updated = getOperator(userId);
            realtimeEventPublisher.publishOperatorStatusUpdated(updated);
            current = updated;
        }

        if ("available".equals(current.status()) && current.lat() != null && current.lng() != null) {
            dispatchService.dispatchOne();
            return getOperator(userId);
        }
        return current;
    }

    /**
     * Updates an operator's GPS location, broadcasts to the admin map, and triggers dispatch if idle and available.
     */
    public void updateLocation(long userId, UpdateLocationRequest request) {
        getOperator(userId);
        operatorRepository.updateLocation(userId, request.lat(), request.lng());

        OperatorResponse updated = getOperator(userId);
        realtimeEventPublisher.publishOperatorLocationUpdated(updated);

        if ("available".equals(updated.status()) && incidentRepository.hasPendingIncidents()) {
            dispatchService.dispatchOne();
        }
    }

    /**
     * Lists operators with optional status filtering for the admin map.
     */
    public PagedResponse<OperatorResponse> getAllOperators(String status, int page, int limit) {
        List<String> statuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 200);
        return operatorRepository.findAll(statuses, validPage, validLimit);
    }

    private String normalizeTargetStatus(String rawStatus) {
        if (rawStatus == null || rawStatus.isBlank()) {
            throw new BadRequestException("INVALID_STATUS", "Status is required");
        }
        String normalized = rawStatus.trim().toLowerCase(Locale.ROOT);
        return switch (normalized) {
            case "available", "on_duty" -> "available";
            case "off_duty" -> "off_duty";
            default -> throw new BadRequestException("INVALID_STATUS", "Status must be 'available' or 'off_duty'");
        };
    }
}
