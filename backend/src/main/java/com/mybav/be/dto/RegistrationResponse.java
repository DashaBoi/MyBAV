package com.mybav.be.dto;
import java.util.*;
public final class RegistrationResponse {
 private RegistrationResponse(){}
 public record Term(String id,String name,String academicYear,int semester){}
 public record Policy(String phase,Integer minCredits,Integer maxCredits,String trialClosesAt,String supplementalClosesAt,String feedbackOpensAt,String feedbackClosesAt){}
 public record Lesson(String id,String date,int shift,String room,String mode){}
 public record Prerequisite(String courseId,String courseCode,String name,String nameEn,int credits,boolean passed){}
 public record Conflict(String sectionId,String sectionCode,String courseName,String courseNameEn,List<Lesson> lessons){}
 public record Section(String id,String sectionCode,String courseId,String courseCode,String courseName,String courseNameEn,int credits,
   String requirementType,List<Integer> rounds,String lecturerName,String department,String publicEmail,String description,String descriptionEn,
   int enrolled,int capacity,List<Lesson> lessons,String enrollmentId,String enrollmentStatus,String continuationResponse,
   String blockedReason,boolean canRegister,boolean canWithdraw,boolean canRespond,List<Prerequisite> prerequisites,List<Conflict> conflicts){}
 public record Page(List<Term> terms,String selectedTermId,Policy policy,int selectedCredits,int missingCredits,List<Section> sections,List<Allocation> allocationResults){
 public Page(List<Term> terms,String term,Policy policy,int credits,int missing,List<Section> sections){this(terms,term,policy,credits,missing,sections,List.of());}
 }
 public record Allocation(String enrollmentId,String sectionId,String outcome,boolean lottery,String runId){}
 public record Command(String sectionId,String action,Boolean continueStudying,String reason,String reasonText){
 public Command(String sectionId,String action,Boolean keep){this(sectionId,action,keep,null,null);}
 }
 public record Result(String code){}
}
