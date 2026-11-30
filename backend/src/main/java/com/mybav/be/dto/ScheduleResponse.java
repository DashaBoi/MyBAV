package com.mybav.be.dto;

import java.util.List;

public record ScheduleResponse(
        String date,
        String role,
        List<ShiftItem> shifts
) {
    public record ShiftItem(
            int shift,
            String label,
            List<LessonItem> lessons
    ) {}

    public record LessonItem(
            String lessonId,
            String sectionId,
            String sectionCode,
            String courseId,
            String courseCode,
            String courseName,
            String lecturerId,
            String lecturerName,
            String room,
            String deliveryMode,
            String status,
            String note
    ) {}
}