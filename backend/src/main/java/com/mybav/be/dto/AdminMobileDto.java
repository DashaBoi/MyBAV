package com.mybav.be.dto;
import java.util.List;
public final class AdminMobileDto {
 private AdminMobileDto(){}
 public record Term(String id,String academicYear,int semester,String name){}
 public record Lecturer(String id,String name){}
 public record Section(String id,String sectionCode,String courseCode,String courseName,String courseNameEn,String lecturerId,String lecturerName,String status,int credits,int capacity,int enrolled,List<Integer> rounds){}
 public record Catalog(String fullName,String language,String today,String selectedTermId,List<Term> terms,List<Lecturer> lecturers,List<Section> sections,List<CalendarResponse.Lesson> todayLessons){}
 public record Student(String id,String studentCode,String fullName,String cohortClassCode,String enrollmentStatus,boolean active){}
 public record Roster(String sectionId,String sectionCode,int capacity,List<Student> students){}
 public record Notice(String title,String body,String audience,String sectionId){}
}
