package com.mybav.be.dto;

import java.util.List;

public final class CalendarResponse {
    private CalendarResponse() {}
    public record Shift(int number, String startTime, String endTime) {}
    public record WeekOption(int number, String startDate, String endDate) {}
    public record RoundOption(int number, String startDate, String endDate, List<WeekOption> weeks) {}
    public record TermOption(String id, String academicYear, int semester, String name,
                             List<RoundOption> rounds) {}
    public record Options(String today, List<Shift> shifts, List<TermOption> terms) {}
    public record Lesson(String lessonId, String sectionId, String sectionCode,
                         String courseCode, String courseName, String lecturerName,
                         int shift, String room, String deliveryMode, String status,
                         String replacesLessonId, String changeReason, String note) {}
    public record Day(String date, List<Lesson> lessons) {}
    public record Week(String startDate, String endDate, String termId, int round,
                       List<Day> days) {}
}
