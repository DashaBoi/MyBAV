package com.mybav.be.service;

import java.time.LocalDate;
import java.util.*;

/** Uses actual term dates; does not assume every university starts semester two in January. */
public final class AcademicTermDefaults {
    private AcademicTermDefaults() {}
    public record Period(LocalDate first, LocalDate last) {}
    public static String choose(List<String> ids, Map<String, Period> periods, LocalDate today) {
        var sorted = ids.stream().distinct().sorted().toList();
        return sorted.stream().filter(id -> {
            var p = periods.get(id);
            return p != null && !today.isBefore(p.first()) && !today.isAfter(p.last());
        }).findFirst().orElse(sorted.isEmpty() ? "" : sorted.getFirst());
    }
}
