package com.mybav.be.dto;
import java.util.*;
public final class RegistrationResponse {
 private RegistrationResponse(){}
 public record Term(String id,String name,String academicYear,int semester){}
 public record Policy(String phase,Integer minCredits,Integer maxCredits,String trialClosesAt,String supplementalClosesAt,String feedbackOpensAt,String feedbackClosesAt){}
 public record Lesson(String id,String date,int shift,String room,String mode){}
 public record Section(String id,String sectionCode,String courseId,String courseCode,String courseName,String courseNameEn,int credits,
   String requirementType,List<Integer> rounds,String lecturerName,String department,String publicEmail,String description,String descriptionEn,
   int enrolled,int capacity,List<Lesson> lessons,String enrollmentId,String enrollmentStatus,String continuationResponse,
   String blockedReason,boolean canRegister,boolean canWithdraw,boolean canRespond){}
 public record Page(List<Term> terms,String selectedTermId,Policy policy,int selectedCredits,int missingCredits,List<Section> sections){}
 public record Command(String sectionId,String action,Boolean continueStudying){}
 public record Result(String code){}
}
