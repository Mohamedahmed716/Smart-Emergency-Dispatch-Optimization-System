package com.dispatch.service;

import com.dispatch.dto.AssignmentResponse;
import com.dispatch.dto.DispatchTriggerResponse;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.repository.AssignmentRepository;
import com.dispatch.repository.AssignmentRepository.DispatchResult;
import com.dispatch.repository.IncidentRepository;
import com.dispatch.repository.OperatorRepository;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;

@Service
public class DispatchService {

    private static final Logger log = LoggerFactory.getLogger(DispatchService.class);
    private static final int MAX_DISPATCHES_PER_TICK = 50;

    private final AssignmentRepository assignmentRepository;
    private final IncidentRepository incidentRepository;
    private final OperatorRepository operatorRepository;
    private final RealtimeEventPublisher realtimeEventPublisher;
    private final boolean schedulerEnabled;
    private final JdbcTemplate jdbcTemplate;

    public DispatchService(
            AssignmentRepository assignmentRepository,
            IncidentRepository incidentRepository,
            OperatorRepository operatorRepository,
            RealtimeEventPublisher realtimeEventPublisher,
            JdbcTemplate jdbcTemplate,
            @Value("${app.dispatch.scheduler-enabled:true}") boolean schedulerEnabled
    ) {
        this.assignmentRepository = assignmentRepository;
        this.incidentRepository = incidentRepository;
        this.operatorRepository = operatorRepository;
        this.realtimeEventPublisher = realtimeEventPublisher;
        this.jdbcTemplate = jdbcTemplate;
        this.schedulerEnabled = schedulerEnabled;
    }

    /**
     * Executes one atomic dispatch transaction for the manual trigger endpoint.
     */
    public DispatchTriggerResponse triggerDispatch() {
        return dispatchOne()
                .map(assignment -> new DispatchTriggerResponse(true, assignment))
                .orElseGet(() -> new DispatchTriggerResponse(false, null));
    }

    /**
     * Calls sp_dispatch_next outside any Spring transaction and broadcasts real-time events if an assignment is created.
     */
    public Optional<AssignmentResponse> dispatchOne() {
        Optional<DispatchResult> resultOpt = assignmentRepository.callDispatchNext();
        if (resultOpt.isEmpty()) {
            return Optional.empty();
        }

        DispatchResult result = resultOpt.get();
        Optional<AssignmentResponse> assignmentOpt = assignmentRepository.findById(result.assignmentId());
        Optional<IncidentResponse> incidentOpt = incidentRepository.findById(result.incidentId());
        OperatorResponse operator = operatorRepository.findByUserId(result.operatorId()).orElse(null);

        if (assignmentOpt.isPresent() && incidentOpt.isPresent()) {
            realtimeEventPublisher.publishAssignmentCreated(assignmentOpt.get(), incidentOpt.get(), operator);
        }
        return assignmentOpt;
    }

    /**
     * Periodically drains pending incidents when available operators with GPS coordinates exist,
     * ensuring priority aging continues to dispatch waiting incidents under load.
     */
    @Scheduled(fixedDelayString = "${app.dispatch.scheduler-delay-ms:2000}")
    public void scheduledDispatch() {
        if (!schedulerEnabled) {
            return;
        }
        try {
            if (!incidentRepository.hasPendingIncidents() || !operatorRepository.hasAvailableOperatorsWithLocation()) {
                return;
            }
            for (int i = 0; i < MAX_DISPATCHES_PER_TICK; i++) {
                if (dispatchOne().isEmpty()) {
                    break;
                }
            }
        } catch (Exception ex) {
            log.warn("Scheduled dispatch tick failed: {}", ex.getMessage());
        }
    }

    /**
     * Resets the dispatch data by clearing assignments and incidents without using Docker.
     */
    @Transactional
    public void resetDispatchData() {
        jdbcTemplate.update("DELETE FROM assignments");
        jdbcTemplate.update("DELETE FROM incidents");
        jdbcTemplate.update("UPDATE operators SET duty_status = 'off_duty'");
    }
}
