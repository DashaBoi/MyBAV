package com.mybav.be.dto;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.List;
public final class AttendanceHistoryDto {
    public record Section(String id,String sectionCode,String courseName,String cohortClasses,String termLabel) {}
    public record Lesson(String id,String date,int shift,String state,int checkedIn,int total,boolean confirmed,boolean sample) {}
    public record Student(String uid,String fullName,String studentCode,String cohortClass,String status,boolean sample) {}
    public record Roster(String lessonId,String courseName,String date,int shift,List<Student> students,
        String revision,boolean canEdit,boolean confirmed) {}
    public record Mark(@NotBlank String uid,@Pattern(regexp="present|late|absent|excused") @NotNull String status) {}
    public record Confirm(@NotBlank String revision,@NotNull @Size(max=400) List<@Valid Mark> students) {}
}
