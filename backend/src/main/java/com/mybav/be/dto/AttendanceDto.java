package com.mybav.be.dto;

import jakarta.validation.constraints.*;
import java.util.List;

public final class AttendanceDto {
    private AttendanceDto() {}
    public record Lesson(String lessonId, String sectionCode, String courseName,
        String lecturerName, String date, int shift, String room,
        boolean online, boolean cancelled, boolean withinWindow) {}
    public record Session(String sessionId, String status, String openedAt,
        String closedAt, String code, String qrPayload, int checkedIn, int total) {}
    public record CheckIn(@NotBlank @Size(max=180) String lessonId,
        @Pattern(regexp="qr|code") @NotNull String method,
        @NotBlank @Size(max=512) String value) {}
    public record Result(String lessonId, String status, String checkedInAt) {}
    public record Today(String date, List<Lesson> lessons) {}
    public record Error(String message) {}
}
