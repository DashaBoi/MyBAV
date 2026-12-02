package com.mybav.be.dto;
import java.util.List;
public final class TeachingLeaveDto {
 private TeachingLeaveDto() {}
 public record Report(String reasonCode,String reasonDetail,String suggestedDate,Integer suggestedShift) {}
 public record Schedule(String date,Integer shift,String room,String deliveryMode) {}
 public record Slot(String lessonId,String date,int shift,String room,String deliveryMode,String status) {}
 public record Request(String id,String status,String reasonCode,String reasonDetail,String suggestedDate,int suggestedShift,
   String submittedAt,String scheduledAt,Slot makeup) {}
 public record Detail(String lessonId,String sectionCode,String courseName,String lecturerName,String language,
   Slot original,Request request,boolean canReport,boolean canSchedule) {}
 public record Page(List<Detail> items,boolean hasMore,String language) {}
}
