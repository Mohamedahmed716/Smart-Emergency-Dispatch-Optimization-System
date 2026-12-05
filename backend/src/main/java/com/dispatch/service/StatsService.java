package com.dispatch.service;

import com.dispatch.dto.StatsResponse;
import com.dispatch.exception.BadRequestException;
import com.dispatch.repository.StatsRepository;
import org.springframework.stereotype.Service;

@Service
public class StatsService {

    private final StatsRepository statsRepository;

    public StatsService(StatsRepository statsRepository) {
        this.statsRepository = statsRepository;
    }

    /**
     * Returns aggregated system metrics backed by MySQL views.
     */
    public StatsResponse getStats(int hours) {
        if (hours < 1 || hours > 720) {
            throw new BadRequestException("INVALID_HOURS", "Hours must be between 1 and 720");
        }
        return statsRepository.getStats(hours);
    }

    /**
     * Performs a lightweight connectivity check against MySQL.
     */
    public boolean isDatabaseUp() {
        try {
            return statsRepository.isDatabaseUp();
        } catch (Exception ex) {
            return false;
        }
    }
}
