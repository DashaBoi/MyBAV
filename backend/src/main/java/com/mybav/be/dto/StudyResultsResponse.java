package com.mybav.be.dto;

import java.util.List;
import java.util.Map;

public record StudyResultsResponse(
    Summary summary, List<Term> terms, String defaultTermId, List<Course> courses) {
    public record Summary(Double gpa4, Double gpa10, String classification,
                          int completedCredits, int requiredCredits, String curriculumName,
                          boolean sample) {}
    public record Term(String id, String academicYear, int semester, int studyYear,
                       Double gpa4, int completedCredits) {}
    public record Course(String courseId, String name, String nameEn, int credits,
                         String termId, int studyYear, int semester,
                         Double totalScore, String letterGrade, Double gradePoint,
                         String status, boolean countsTowardGpa,
                         List<Map<String, Object>> componentScores) {}
}
