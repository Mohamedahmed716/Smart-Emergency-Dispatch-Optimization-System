package com.dispatch.dto;

import java.util.List;

public record StatsResponse(
        ResponseTimeSeconds responseTimeSeconds,
        UnitUtilization unitUtilization,
        IncidentCounts incidents,
        List<HourlyIncidentCount> incidentsPerHour
) {
    public record ResponseTimeSeconds(double avg, double min, double max) {}

    public record UnitUtilization(long onDuty, long busy, long available, long offDuty, double utilizationRate) {}

    public record IncidentCounts(long pending, long assigned, long arrived, long resolved) {}

    public record HourlyIncidentCount(String hour, long count) {}
}
