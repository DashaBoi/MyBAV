package com.mybav.be.service;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.DocumentSnapshot;
import com.mybav.be.dto.CalendarResponse.*;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.CalendarRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.util.*;

@Service
public class CalendarService {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final List<Shift> SHIFTS = List.of(
            new Shift(1, "07:30", "09:30"), new Shift(2, "09:45", "11:45"),
            new Shift(3, "13:00", "15:00"), new Shift(4, "15:15", "17:15"));
    private final CalendarRepository repo;
    public CalendarService(CalendarRepository repo) { this.repo = repo; }

    private record Access(UserResponse user, Map<String, DocumentSnapshot> sections) {}
    private static final class Period {
        LocalDate first, last;
        Period(LocalDate first, LocalDate last) { this.first = first; this.last = last; }
        void include(LocalDate a, LocalDate b) {
            if (a.isBefore(first)) first = a;
            if (b.isAfter(last)) last = b;
        }
    }

    private Access access(UserResponse user) {
        Set<String> ids = new LinkedHashSet<>();
        switch (user.role()) {
            case "student" -> {
                for (DocumentSnapshot e : repo.enrollments(user.uid())) {
                    String status = text(e, "status");
                    if (status.equals("official") || status.equals("trial")) ids.add(text(e, "sectionId"));
                }
            }
            case "lecturer" -> {
                for (DocumentSnapshot s : repo.lecturerSections(user.uid())) ids.add(s.getId());
                // Include classes where this lecturer substitutes for another lecturer.
                for (DocumentSnapshot l : repo.lecturerLessons(user.uid())) ids.add(text(l, "sectionId"));
            }
            case "admin" -> {
                for (DocumentSnapshot s : repo.allSections()) ids.add(s.getId());
            }
            default -> throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        }
        Map<String, DocumentSnapshot> sections = repo.many("class_sections", ids);
        for (String id : ids) present(sections, id);
        return new Access(user, sections);
    }

    public Options options(UserResponse user) { return options(access(user)); }

    private Options options(Access access) {
        Map<String, Map<Integer, Period>> periods = new TreeMap<>();

        // Danh sách học kỳ, đợt và tuần dùng chung cho các tài khoản.
        for (DocumentSnapshot section : repo.allSections()) {
            String term = text(section, "termId");
            LocalDate first = date(section, "startDate"), last = date(section, "endDate");
            if (last.isBefore(first)) throw new IllegalStateException("Invalid class dates: " + section.getId());
            for (int round : rounds(section)) {
                Map<Integer, Period> byRound = periods.computeIfAbsent(term, key -> new TreeMap<>());
                Period period = byRound.get(round);
                if (period == null) byRound.put(round, new Period(first, last));
                else period.include(first, last);
            }
        }
        Map<String, DocumentSnapshot> terms = repo.many("academic_terms", periods.keySet());
        List<TermOption> result = new ArrayList<>();
        for (Map.Entry<String, Map<Integer, Period>> item : periods.entrySet()) {
            DocumentSnapshot term = present(terms, item.getKey());
            int semester = integer(term.get("semester"));
            if (semester < 1 || semester > 3) throw new IllegalStateException("Invalid semester");
            List<RoundOption> roundOptions = new ArrayList<>();
            for (Map.Entry<Integer, Period> entry : item.getValue().entrySet()) {
                Period p = entry.getValue();
                List<WeekOption> weeks = new ArrayList<>();
                LocalDate monday = p.first.minusDays(p.first.getDayOfWeek().getValue() - 1);
                int n = 1;
                for (LocalDate d = monday; !d.isAfter(p.last); d = d.plusWeeks(1)) {
                    if (n > 200) throw new IllegalStateException("Class period is too long");
                    weeks.add(new WeekOption(n++, d.toString(), d.plusDays(6).toString()));
                }
                roundOptions.add(new RoundOption(entry.getKey(), p.first.toString(), p.last.toString(), weeks));
            }
            result.add(new TermOption(term.getId(), text(term, "academicYear"), semester,
                    text(term, "name"), List.copyOf(roundOptions)));
        }
        result.sort(Comparator.comparing(TermOption::academicYear).thenComparingInt(TermOption::semester));
        return new Options(LocalDate.now(ZONE).toString(), SHIFTS, List.copyOf(result));
    }

    public Week week(UserResponse user, LocalDate start, String termId, int round) {
        if (start.getDayOfWeek() != DayOfWeek.MONDAY || round < 1) badRequest();
        Access access = access(user);
        TermOption term = options(access).terms().stream()
                .filter(t -> t.id().equals(termId)).findFirst()
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST));
        RoundOption selectedRound = term.rounds().stream().filter(r -> r.number() == round)
                .findFirst().orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST));
        if (selectedRound.weeks().stream().noneMatch(w -> w.startDate().equals(start.toString()))) badRequest();

        Set<String> sectionIds = new HashSet<>();
        for (DocumentSnapshot s : access.sections().values()) {
            if (termId.equals(text(s, "termId")) && rounds(s).contains(round)) sectionIds.add(s.getId());
        }
        List<DocumentSnapshot> lessons = new ArrayList<>();
        Set<String> courseIds = new LinkedHashSet<>(), lecturerIds = new LinkedHashSet<>();
        LocalDate end = start.plusDays(6);
        for (DocumentSnapshot l : repo.lessonsBetween(start.toString(), end.toString())) {
            if (!sectionIds.contains(l.getString("sectionId"))) continue;
            if (user.role().equals("lecturer") && !user.uid().equals(l.getString("lecturerId"))) continue;
            if (!termId.equals(text(l, "termId"))) throw new IllegalStateException("Lesson term mismatch");
            DocumentSnapshot section = present(access.sections(), text(l, "sectionId"));
            courseIds.add(text(section, "courseId"));
            lecturerIds.add(text(l, "lecturerId"));
            lessons.add(l);
        }
        Map<String, DocumentSnapshot> courses = repo.many("courses", courseIds);
        Map<String, DocumentSnapshot> lecturers = repo.many("users", lecturerIds);
        Map<String, List<Lesson>> grouped = new LinkedHashMap<>();
        for (int i = 0; i < 7; i++) grouped.put(start.plusDays(i).toString(), new ArrayList<>());
        for (DocumentSnapshot l : lessons) {
            DocumentSnapshot section = present(access.sections(), text(l, "sectionId"));
            DocumentSnapshot course = present(courses, text(section, "courseId"));
            DocumentSnapshot lecturer = present(lecturers, text(l, "lecturerId"));
            if (!text(lecturer, "role").equals("lecturer")) throw new IllegalStateException("Invalid lecturer");
            int shift = integer(l.get("shift"));
            if (shift < 1 || shift > 4) throw new IllegalStateException("Invalid shift");
            String status = text(l, "status");
            if (!Set.of("scheduled", "completed", "cancelled").contains(status)) throw new IllegalStateException("Invalid lesson status");
            if ("cancelled".equals(section.getString("status"))) status = "cancelled";
            String room = text(l, "room"), mode = l.getString("deliveryMode");
            if (mode == null || mode.isBlank()) mode = room.equalsIgnoreCase("ONLINE") ? "online" : "offline";
            if (!Set.of("online", "offline").contains(mode)) throw new IllegalStateException("Invalid delivery mode");
            String day = text(l, "lessonDate");
            if (!grouped.containsKey(day)) throw new IllegalStateException("Invalid lesson date");
            grouped.get(day).add(new Lesson(l.getId(), section.getId(), text(section, "sectionCode"),
                    text(course, "courseCode"), DisplayLanguage.field(course, "name", "nameEn"), text(lecturer, "fullName"),
                    shift, room, mode, status, l.getString("replacesLessonId"),
                    l.getString("changeReason"), l.getString("note")));
        }
        List<Day> days = new ArrayList<>();
        grouped.forEach((day, values) -> {
            values.sort(Comparator.comparingInt(Lesson::shift).thenComparing(Lesson::sectionCode));
            days.add(new Day(day, List.copyOf(values)));
        });
        return new Week(start.toString(), end.toString(), termId, round, List.copyOf(days));
    }

    private static Set<Integer> rounds(DocumentSnapshot document) {
        Object raw = document.get("teachingRounds");
        if (!(raw instanceof List<?> values) || values.isEmpty()) throw new IllegalStateException("Missing teachingRounds");
        Set<Integer> result = new TreeSet<>();
        for (Object value : values) {
            int round = integer(value);
            if (round < 1) throw new IllegalStateException("Invalid round");
            result.add(round);
        }
        return result;
    }
    private static int integer(Object value) {
        if (!(value instanceof Number n) || n.doubleValue() != n.intValue()) throw new IllegalStateException("Invalid integer field");
        return n.intValue();
    }
    private static LocalDate date(DocumentSnapshot d, String key) {
        Timestamp value = d.getTimestamp(key);
        if (value == null) throw new IllegalStateException("Missing timestamp " + key);
        return value.toDate().toInstant().atZone(ZONE).toLocalDate();
    }
    private static String text(DocumentSnapshot d, String key) {
        String value = d.getString(key);
        if (value == null || value.isBlank()) throw new IllegalStateException("Missing " + key + " in " + d.getReference().getPath());
        return value;
    }
    private static DocumentSnapshot present(Map<String, DocumentSnapshot> values, String id) {
        DocumentSnapshot d = values.get(id);
        if (d == null || !d.exists()) throw new IllegalStateException("Missing related document " + id);
        return d;
    }
    private static void badRequest() { throw new ResponseStatusException(HttpStatus.BAD_REQUEST); }
}
