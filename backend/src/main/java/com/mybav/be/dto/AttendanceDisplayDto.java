package com.mybav.be.dto;
import jakarta.validation.constraints.*;
public final class AttendanceDisplayDto {
    private AttendanceDisplayDto(){}
    public record Request(@NotBlank @Size(max=180) String sessionId,
        @NotBlank @Size(max=128) String token){}
    public record Display(String courseName,String courseCode,String sectionCode,
        String date,int shift,String room,String code,String qrPayload,String openedAt,int checkedIn,int total){}
}
