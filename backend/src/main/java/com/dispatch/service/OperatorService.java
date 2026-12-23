package com.dispatch.service;

import com.dispatch.dto.OperatorResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.dto.UpdateLocationRequest;
import com.dispatch.dto.UpdateOperatorStatusRequest;
import com.dispatch.exception.BadRequestException;
import com.dispatch.exception.ConflictException;
import com.dispatch.exception.NotFoundException;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.websocket.OperatorLocationBuffer;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
public class OperatorService {

    private static final Set<String> ALLOWED_STATUSES = Set.of("off_duty", "available", "on_mission", "busy");

    private final OperatorRepository operatorRepository;
    private final DispatchService dispatchService;
    private final RealtimeEventPublisher realtimeEventPublisher;
    private final OperatorLocationBuffer operatorLocationBuffer;

    public OperatorService(
            OperatorRepository operatorRepository,
            DispatchService dispatchService,
            RealtimeEventPublisher realtimeEventPublisher,
            OperatorLocationBuffer operatorLocationBuffer
    ) {
        this.operatorRepository = operatorRepository;
        this.dispatchService = dispatchService;
        this.realtimeEventPublisher = realtimeEventPublisher;
        this.operatorLocationBuffer = operatorLocationBuffer;
    }

    public OperatorResponse getOperator(long userId) {
        OperatorResponse operator = operatorRepository.findByUserId(userId)
                .orElseThrow(() -> new NotFoundException("OPERATOR_NOT_FOUND", "Operator not found"));
        return operatorLocationBuffer.overlay(operator);
    }

    public OperatorResponse updateStatus(long userId, UpdateOperatorStatusRequest request) {
        operatorLocationBuffer.flushOne(userId);
        OperatorResponse current = getOperator(userId);
        String targetStatus = normalizeTargetStatus(request.status());

        if ("on_mission".equals(current.status())
                || "busy".equals(current.status())
                || current.activeAssignmentId() != null) {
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

    public void updateLocation(long userId, UpdateLocationRequest request) {
        operatorLocationBuffer.record(userId, request.lat(), request.lng());
    }

    public PagedResponse<OperatorResponse> getAllOperators(String status, int page, int limit) {
        List<String> rawStatuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        List<String> statuses = rawStatuses.stream()
                .map(s -> "busy".equals(s) ? "on_mission" : s)
                .distinct()
                .toList();
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 200);
        PagedResponse<OperatorResponse> pageResult = operatorRepository.findAll(statuses, validPage, validLimit);
        return new PagedResponse<>(
                operatorLocationBuffer.overlayAll(pageResult.items()),
                pageResult.page(),
                pageResult.limit(),
                pageResult.total()
        );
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
