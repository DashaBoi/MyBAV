package com.mybav.be.dto;

import java.util.List;

public final class LecturerResponse {
    private LecturerResponse() {}
    public record Card(String uid,String fullName,String avatarUrl,String department,String departmentEn,
        String position,String positionEn,String updatedAt) {}
    public record Course(String courseId,String courseCode,String name,String nameEn,int credits) {}
    public record Qualification(String abbreviation,String abbreviationEn,String degree,String degreeEn,
        String field,String fieldEn) {}
    public record Detail(Card profile,String bio,String bioEn,String academicTitle,String academicTitleEn,
        List<Course> courses,String researchUrl,String publicEmail,String publicPhoneNumber,
        String office,String officeEn,List<Qualification> qualifications,
        List<String> specializations,List<String> specializationsEn) {}
}
