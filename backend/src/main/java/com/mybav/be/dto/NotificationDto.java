package com.mybav.be.dto;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.List;
public final class NotificationDto {
    private NotificationDto(){}
    public record Attachment(@NotBlank @Size(max=180)String name,@NotBlank @Size(max=2048)String url,@NotBlank @Size(max=120)String mimeType){}
    public record Item(String id,String notificationId,String title,String summary,String type,String category,
        String source,String createdAt,String readAt){}
    public record Page(List<Item> items,String nextCursor){}
    public record Summary(long unreadCount){}
    public record LessonTarget(String id,String termId,List<Integer> rounds,String date,int shift,String sectionCode,
        String courseName,String lecturerName,String room,String status,String note){}
    public record Detail(Item item,String content,List<Attachment> attachments,LessonTarget lesson){}
    public record ReadBatch(String before,int changed,boolean remaining){}
    public record Publish(@NotBlank @Size(max=180)String title,@NotBlank @Size(max=1000)String summary,
        @Size(max=100000)String content,@NotNull @Size(max=12)List<@Valid Attachment> attachments,
        @NotBlank String type,@NotBlank String audience,String sectionId,
        String targetType,String targetId){}
    public record Published(String notificationId,int recipients){}
    public record Message(String message){}
}
