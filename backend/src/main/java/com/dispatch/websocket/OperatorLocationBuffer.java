package com.dispatch.websocket;

import com.dispatch.dto.OperatorLocationUpdate;
import com.dispatch.dto.OperatorResponse;
import com.dispatch.repository.OperatorRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class OperatorLocationBuffer {

    private static final Logger log = LoggerFactory.getLogger(OperatorLocationBuffer.class);

    private final OperatorRepository operatorRepository;
    private final RealtimeEventPublisher realtimeEventPublisher;
    private final ConcurrentHashMap<Long, OperatorLocationUpdate> latestLocations = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, OperatorLocationUpdate> dirtyForDb = new ConcurrentHashMap<>();

    public OperatorLocationBuffer(
            OperatorRepository operatorRepository,
            RealtimeEventPublisher realtimeEventPublisher
    ) {
        this.operatorRepository = operatorRepository;
        this.realtimeEventPublisher = realtimeEventPublisher;
    }

    public void record(long userId, BigDecimal lat, BigDecimal lng) {
        OperatorLocationUpdate update = new OperatorLocationUpdate(userId, lat, lng, Instant.now());
        latestLocations.put(userId, update);
        dirtyForDb.put(userId, update);
        realtimeEventPublisher.publishOperatorLocationUpdated(update);
    }

    public void flushOne(long userId) {
        OperatorLocationUpdate pending = dirtyForDb.get(userId);
        if (pending != null && dirtyForDb.remove(userId, pending)) {
            operatorRepository.updateLocation(userId, pending.lat(), pending.lng());
        }
    }

    public OperatorResponse overlay(OperatorResponse operator) {
        OperatorLocationUpdate latest = latestLocations.get(operator.userId());
        if (latest == null) {
            return operator;
        }
        return new OperatorResponse(
                operator.userId(),
                operator.name(),
                operator.email(),
                operator.status(),
                latest.lat(),
                latest.lng(),
                latest.updatedAt(),
                operator.activeAssignmentId(),
                operator.activeIncidentId()
        );
    }

    public List<OperatorResponse> overlayAll(List<OperatorResponse> operators) {
        if (latestLocations.isEmpty() || operators.isEmpty()) {
            return operators;
        }
        List<OperatorResponse> result = new ArrayList<>(operators.size());
        for (OperatorResponse op : operators) {
            result.add(overlay(op));
        }
        return result;
    }

    public void clear() {
        latestLocations.clear();
        dirtyForDb.clear();
    }

    @Scheduled(fixedDelayString = "${app.realtime.location-db-flush-ms:500}")
    public void flushToDatabase() {
        if (dirtyForDb.isEmpty()) {
            return;
        }
        List<OperatorLocationUpdate> batch = new ArrayList<>();
        for (Map.Entry<Long, OperatorLocationUpdate> entry : dirtyForDb.entrySet()) {
            if (dirtyForDb.remove(entry.getKey(), entry.getValue())) {
                batch.add(entry.getValue());
            }
        }
        if (batch.isEmpty()) {
            return;
        }
        try {
            operatorRepository.batchUpdateLocations(batch);
        } catch (Exception ex) {
            log.warn("Batched operator location flush failed: {}", ex.getMessage());
            for (OperatorLocationUpdate item : batch) {
                dirtyForDb.putIfAbsent(item.userId(), item);
            }
        }
    }
}
