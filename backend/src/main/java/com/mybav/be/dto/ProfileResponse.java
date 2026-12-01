package com.mybav.be.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

public record ProfileResponse(
        String uid, String fullName, String email, String role,
        String studentCode, String cohortClassCode, String programCode,
        String department, String position, String curriculumName,
        String curriculumStatus, Integer requiredCredits, Integer completedCredits,
        Settings settings) {
    public record Settings(
            @NotNull @Pattern(regexp = "vi|en") String language,
            @NotNull Boolean generalNotifications,
            @NotNull Boolean scheduleReminders,
            @NotNull Boolean classChanges) {}
    public record Message(String message) {}
}
