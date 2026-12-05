package com.dispatch.service;

import com.dispatch.dto.CreateIncidentRequest;
import com.dispatch.dto.IncidentResponse;
import com.dispatch.dto.PagedResponse;
import com.dispatch.exception.BadRequestException;
import com.dispatch.exception.ForbiddenException;
import com.dispatch.exception.NotFoundException;
import com.dispatch.repository.IncidentRepository;
import com.dispatch.security.UserPrincipal;
import com.dispatch.websocket.RealtimeEventPublisher;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
public class IncidentService {

    private static final Set<String> ALLOWED_STATUSES = Set.of("pending", "assigned", "arrived", "resolved");

    private final IncidentRepository incidentRepository;
    private final DispatchService dispatchService;
    private final RealtimeEventPublisher realtimeEventPublisher;

    public IncidentService(
            IncidentRepository incidentRepository,
            DispatchService dispatchService,
            RealtimeEventPublisher realtimeEventPublisher
    ) {
        this.incidentRepository = incidentRepository;
        this.dispatchService = dispatchService;
        this.realtimeEventPublisher = realtimeEventPublisher;
    }

    /**
     * Creates a new incident, notifies the admin map, attempts immediate dispatch, and returns the latest state.
     */
    public IncidentResponse createIncident(long citizenId, CreateIncidentRequest request) {
        long incidentId = incidentRepository.insert(
                citizenId,
                request.lat(),
                request.lng(),
                request.severity(),
                request.description()
        );
        IncidentResponse created = incidentRepository.findById(incidentId)
                .orElseThrow(() -> new IllegalStateException("Created incident could not be reloaded"));

        realtimeEventPublisher.publishIncidentCreated(created);
        dispatchService.dispatchOne();

        return incidentRepository.findById(incidentId).orElse(created);
    }

    /**
     * Lists incidents reported by a specific citizen.
     */
    public PagedResponse<IncidentResponse> getMyIncidents(long citizenId, String status, int page, int limit) {
        List<String> statuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 100);
        return incidentRepository.findByCitizenId(citizenId, statuses, validPage, validLimit);
    }

    /**
     * Lists all incidents with optional severity/status filters and priority or recency sorting.
     */
    public PagedResponse<IncidentResponse> getAllIncidents(
            Integer severity,
            Integer minSeverity,
            Integer maxSeverity,
            String status,
            String sort,
            int page,
            int limit
    ) {
        validateSeverity(severity, "severity");
        validateSeverity(minSeverity, "minSeverity");
        validateSeverity(maxSeverity, "maxSeverity");

        Integer effectiveMin = severity != null ? severity : minSeverity;
        Integer effectiveMax = severity != null ? severity : maxSeverity;
        if (effectiveMin != null && effectiveMax != null && effectiveMin > effectiveMax) {
            throw new BadRequestException("INVALID_SEVERITY_RANGE", "minSeverity cannot exceed maxSeverity");
        }

        List<String> statuses = ServiceValidation.parseAllowedStatuses(status, ALLOWED_STATUSES);
        String normalizedSort = normalizeSort(sort);
        int validPage = ServiceValidation.normalizePage(page);
        int validLimit = ServiceValidation.normalizeLimit(limit, 200);

        return incidentRepository.findAll(effectiveMin, effectiveMax, statuses, normalizedSort, validPage, validLimit);
    }

    /**
     * Returns an incident by ID if the caller is an admin, reporting citizen, or assigned operator.
     */
    public IncidentResponse getIncidentById(long id, UserPrincipal principal) {
        IncidentResponse incident = incidentRepository.findById(id)
                .orElseThrow(() -> new NotFoundException("INCIDENT_NOT_FOUND", "Incident not found"));

        if (!incidentRepository.canAccessIncident(id, principal.getUserId(), principal.getRole())) {
            throw new ForbiddenException("INCIDENT_FORBIDDEN", "You do not have permission to view this incident");
        }
        return incident;
    }

    private void validateSeverity(Integer value, String fieldName) {
        if (value != null && (value < 1 || value > 5)) {
            throw new BadRequestException("INVALID_SEVERITY", fieldName + " must be between 1 and 5");
        }
    }

    private String normalizeSort(String sort) {
        if (sort == null || sort.isBlank()) {
            return "priority";
        }
        String normalized = sort.trim().toLowerCase(Locale.ROOT);
        if (!"priority".equals(normalized) && !"created_at".equals(normalized)) {
            throw new BadRequestException("INVALID_SORT", "Unsupported sort parameter: " + sort);
        }
        return normalized;
    }
}
