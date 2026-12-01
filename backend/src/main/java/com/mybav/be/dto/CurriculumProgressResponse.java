package com.mybav.be.dto;

import java.util.List;

public record CurriculumProgressResponse(String curriculumId, String curriculumName,
    String curriculumNameEn, String department, String departmentEn,
    int completedCredits, int requiredCredits, int remainingCredits, String currentTermId,
    List<Semester> semesters) {
    public record Semester(String id, String academicYear, int studyYear, int semester,
        int completedCredits, int requiredCredits, int failedCount, List<Group> groups) {}
    public record Group(String id, String requirementType, String name, String nameEn,
        int completedCredits, int requiredCredits, List<Course> courses) {}
    public record Course(String courseId, String name, String nameEn, int credits,
        String status, boolean countsTowardCredits, Double totalScore, String letterGrade,
        Integer lecturePeriods, Integer practicalPeriods, String department, String departmentEn,
        List<Dependency> precedingCourses, List<Dependency> prerequisites) {}
    public record Dependency(String courseId, String name, String nameEn, boolean passed) {}
}
