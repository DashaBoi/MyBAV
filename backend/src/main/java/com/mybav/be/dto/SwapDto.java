package com.mybav.be.dto;
import java.util.List;
public final class SwapDto {
 private SwapDto(){}
 public record WeekSlot(int weekday,int shift){}
 public record Section(String id,String sectionCode,String courseId,String courseCode,String courseName,String courseNameEn,String termId,int credits,String lecturerName,List<Integer> rounds,List<WeekSlot> schedule){}
 public record Post(String id,String ownerId,String ownerName,Section from,Section to,String status,String createdAt,String expiresAt,String completedAt,boolean canPropose,String reason,int pendingCount){}
 public record Proposal(String id,String postId,String ownerId,String proposerId,String proposerName,Section from,Section to,String status,String createdAt,String expiresAt,String completedAt,boolean canConfirm,String reason){}
 public record Page(String language,String now,List<Post> posts,List<Proposal> proposals,List<Section> sources,List<Section> targets){}
 public record NewPost(String fromSectionId,String toSectionId,String requestId){}
 public record Evaluation(boolean allowed,String reason,Section from,Section to){}
 public record Result(String id,String code,String reason){}
 public record Decision(String action){}
}
