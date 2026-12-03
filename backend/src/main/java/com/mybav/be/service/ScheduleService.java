package com.mybav.be.service;

import com.google.cloud.firestore.DocumentSnapshot;
import com.google.cloud.firestore.QueryDocumentSnapshot;

import com.mybav.be.dto.ScheduleResponse;
import com.mybav.be.dto.ScheduleResponse.LessonItem;
import com.mybav.be.dto.ScheduleResponse.ShiftItem;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.ScheduleRepository;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Service
public class ScheduleService {

    private final ScheduleRepository repository;

    public ScheduleService(ScheduleRepository repository) {
        this.repository = repository;
    }

    public ScheduleResponse getSchedule(
            UserResponse user,
            LocalDate date
    ) {
        String role = user.role();

        if (!Set.of("student", "lecturer", "admin").contains(role)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN
            );
        }

        Set<String> enrolledSectionIds = new HashSet<>();

        if ("student".equals(role)) {
            for (DocumentSnapshot enrollment
                    : repository.findEnrollments(user.uid())) {

                String status = required(
                        enrollment,
                        "status"
                );

                if ("official".equals(status)
                        || "trial".equals(status)) {
                    enrolledSectionIds.add(
                            required(enrollment, "sectionId")
                    );
                }
            }

            if (enrolledSectionIds.isEmpty()) {
                return emptySchedule(date, role);
            }
        }

        List<QueryDocumentSnapshot> visibleLessons =
                new ArrayList<>();

        for (QueryDocumentSnapshot lesson
                : repository.findLessonsByDate(date.toString())) {

            boolean canView;

            switch (role) {
                case "student" -> canView =
                        enrolledSectionIds.contains(
                                lesson.getString("sectionId")
                        );

                case "lecturer" -> canView =
                        user.uid().equals(
                                lesson.getString("lecturerId")
                        );

                case "admin" -> canView = true;

                default -> canView = false;
            }

            if (canView) {
                visibleLessons.add(lesson);
            }
        }

        if (visibleLessons.isEmpty()) {
            return emptySchedule(date, role);
        }

        Set<String> sectionIds = new LinkedHashSet<>();
        Set<String> lecturerIds = new LinkedHashSet<>();

        for (DocumentSnapshot lesson : visibleLessons) {
            sectionIds.add(required(lesson, "sectionId"));
            lecturerIds.add(required(lesson, "lecturerId"));
        }

        Map<String, DocumentSnapshot> sections =
                repository.findByIds(
                        "class_sections",
                        sectionIds
                );

        Set<String> courseIds = new LinkedHashSet<>();

        for (String sectionId : sectionIds) {
            DocumentSnapshot section =
                    existing(sections, sectionId);

            courseIds.add(required(section, "courseId"));
        }

        Map<String, DocumentSnapshot> courses =
                repository.findByIds("courses", courseIds);

        Map<String, DocumentSnapshot> lecturers =
                repository.findByIds("users", lecturerIds);

        List<List<LessonItem>> grouped = new ArrayList<>();

        for (int i = 0; i < 4; i++) {
            grouped.add(new ArrayList<>());
        }

        for (DocumentSnapshot lesson : visibleLessons) {
            int shift = readShift(lesson);

            String sectionId = required(lesson, "sectionId");

            DocumentSnapshot section =
                    existing(sections, sectionId);

            String courseId = required(section, "courseId");

            DocumentSnapshot course =
                    existing(courses, courseId);

            String lecturerId =
                    required(lesson, "lecturerId");

            DocumentSnapshot lecturer =
                    existing(lecturers, lecturerId);

            if (!"lecturer".equals(
                    required(lecturer, "role")
            )) {
                throw new IllegalStateException(
                        "Invalid lecturer role: " + lecturerId
                );
            }

            if (!required(lesson, "termId").equals(
                    required(section, "termId")
            )) {
                throw new IllegalStateException(
                        "Lesson term mismatch: "
                                + lesson.getReference().getPath()
                );
            }

            String status = required(lesson, "status");

            if (!Set.of(
                    "scheduled",
                    "completed",
                    "cancelled"
            ).contains(status)) {
                throw new IllegalStateException(
                        "Invalid lesson status."
                );
            }

            // Nếu cả lớp bị hủy thì ca cũng hiển thị đã hủy.
            if ("cancelled".equals(
                    section.getString("status")
            )) {
                status = "cancelled";
            }

            String room = required(lesson, "room");

            String mode = lesson.getString("deliveryMode");

            // Hỗ trợ document cũ chưa có deliveryMode.
            if (mode == null || mode.isBlank()) {
                mode = "ONLINE".equalsIgnoreCase(room)
                        ? "online"
                        : "offline";
            }

            if (!Set.of("online", "offline").contains(mode)) {
                throw new IllegalStateException(
                        "Invalid delivery mode."
                );
            }

            LessonItem item = new LessonItem(
                    lesson.getId(),
                    sectionId,
                    required(section, "sectionCode"),
                    courseId,
                    required(course, "courseCode"),
                    DisplayLanguage.field(course, "name", "nameEn"),
                    lecturerId,
                    required(lecturer, "fullName"),
                    room,
                    mode,
                    status,
                    lesson.getString("note")
            );

            grouped.get(shift - 1).add(item);
        }

        List<ShiftItem> shifts = new ArrayList<>();

        for (int shift = 1; shift <= 4; shift++) {
            List<LessonItem> items = grouped.get(shift - 1);

            items.sort(
                    Comparator.comparing(
                            LessonItem::sectionCode
                    ).thenComparing(LessonItem::lessonId)
            );

            shifts.add(
                    new ShiftItem(
                            shift,
                            "Ca " + shift,
                            List.copyOf(items)
                    )
            );
        }

        return new ScheduleResponse(
                date.toString(),
                role,
                List.copyOf(shifts)
        );
    }

    private static ScheduleResponse emptySchedule(
            LocalDate date,
            String role
    ) {
        List<ShiftItem> shifts = new ArrayList<>();

        for (int shift = 1; shift <= 4; shift++) {
            shifts.add(
                    new ShiftItem(
                            shift,
                            "Ca " + shift,
                            List.of()
                    )
            );
        }

        return new ScheduleResponse(
                date.toString(),
                role,
                List.copyOf(shifts)
        );
    }

    private static String required(
            DocumentSnapshot document,
            String field
    ) {
        String value = document.getString(field);

        if (value == null || value.isBlank()) {
            throw new IllegalStateException(
                    "Missing field " + field
                            + " in "
                            + document.getReference().getPath()
            );
        }

        return value;
    }

    private static DocumentSnapshot existing(
            Map<String, DocumentSnapshot> documents,
            String id
    ) {
        DocumentSnapshot document = documents.get(id);

        if (document == null || !document.exists()) {
            throw new IllegalStateException(
                    "Missing related document: " + id
            );
        }

        return document;
    }

    private static int readShift(
            DocumentSnapshot lesson
    ) {
        Object value = lesson.get("shift");

        if (!(value instanceof Number number)) {
            throw new IllegalStateException(
                    "Lesson shift must be a number."
            );
        }

        int shift = number.intValue();

        if (shift < 1
                || shift > 4
                || number.doubleValue() != shift) {
            throw new IllegalStateException(
                    "Lesson shift must be from 1 to 4."
            );
        }

        return shift;
    }
}