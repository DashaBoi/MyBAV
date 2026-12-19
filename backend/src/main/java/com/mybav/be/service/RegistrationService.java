package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.dto.RegistrationResponse.*;
import com.mybav.be.service.RegistrationRules.*;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.TimeUnit;
import static com.mybav.be.service.RegistrationRules.HOLDS;

@Service
public class RegistrationService {
  private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
  private final Firestore db;
  private final RegistrationAllocationService allocation;
  private CollectionReference collection(String name, String uid) {
    return db.collection(RegistrationDemoRules.collection(name, uid));
  }
  public RegistrationService(FirebaseApp app, RegistrationAllocationService allocation) {
    db = FirestoreClient.getFirestore(app);
    this.allocation = allocation;
  }
  public static final class Rejected extends RuntimeException {
    private static final long serialVersionUID = 1;
    public final String code;
    public Rejected(String code) {
      super(code);
      this.code = code;
    }
  }
  private static void student(UserResponse user) {
    if (!"student".equals(user.role())) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
  }
  private record Snapshot(DocumentSnapshot student, DocumentSnapshot term, Map < String, DocumentSnapshot > sections,
    List < DocumentSnapshot > enrollments, Map < String, Map < String, Object >> courses, Map < String, Map < String, Object >> requirements,
    Set < String > passed, Map < String, List < Lesson >> lessons, RegistrationRules.Policy policy) {}
  private < T > T read(ApiFuture < T > future) {
    try {
      return future.get(35, TimeUnit.SECONDS);
    } catch (InterruptedException e) {
      Thread.currentThread().interrupt();
      throw new IllegalStateException(e);
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }
  private DocumentSnapshot doc(Transaction tx, DocumentReference ref) {
    return read(tx == null ? ref.get() : tx.get(ref));
  }
  private List < DocumentSnapshot > query(Transaction tx, Query query) {
    return new ArrayList < > (read(tx == null ? query.get() : tx.get(query)).getDocuments());
  }
  private Map < String, DocumentSnapshot > many(Transaction tx, String collection, Collection < String > ids) {
    Map < String, DocumentSnapshot > out = new HashMap < > ();
    var list = ids.stream().filter(v -> v != null && !v.isBlank()).distinct().toList();
    for (int offset = 0; offset < list.size(); offset += 100) {
      var refs = list.subList(offset, Math.min(offset + 100, list.size())).stream().map(v -> db.collection(collection).document(v)).toArray(DocumentReference[]::new);
      for (var d: read(tx == null ? db.getAll(refs) : tx.getAll(refs)))
        if (d.exists()) out.put(d.getId(), d);
    }
    return out;
  }
  private Snapshot load(Transaction tx, String uid, String termId) {
    var profile = doc(tx, db.collection("student_profiles").document(uid));
    if (!profile.exists()) throw new Rejected("PROFILE_MISSING");
    var term = doc(tx, collection("academic_terms", uid).document(termId));
    if (!term.exists()) throw new Rejected("TERM_MISSING");
    if (!RegistrationDemoRules.access(term.getId(), term.getData(), uid)) throw new Rejected("TERM_MISSING");
    Map < String, Map < String, Object >> reqs = new LinkedHashMap < > ();
    String curriculum = text(profile, "curriculumId");
    if (!curriculum.isEmpty()) {
      var plan = doc(tx, db.collection("curricula").document(curriculum));
      if (plan.exists())
        for (var r: maps(plan.get("courseRequirements"))) {
          String id = text(r, "courseId");
          if (!id.isEmpty()) reqs.putIfAbsent(id, r);
        }
    }
    Map < String, DocumentSnapshot > sections = new HashMap < > ();
    for (var d: query(tx, collection("class_sections", uid).whereEqualTo("termId", termId))) sections.put(d.getId(), d);
    var enrollments = query(tx, collection("enrollments", uid).whereEqualTo("studentId", uid));
    Set < String > ids = new HashSet < > (reqs.keySet());
    sections.values().forEach(s -> ids.add(text(s, "courseId")));
    enrollments.forEach(e -> ids.add(text(e, "courseId")));
    Map < String, Map < String, Object >> courses = new HashMap < > ();
    many(tx, RegistrationDemoRules.collection("courses", uid), ids).forEach((id, d) -> courses.put(id, d.getData()));
    Set < String > dependencies = new HashSet < > ();
    courses.values().forEach(c -> dependencies.addAll(strings(c.get("prerequisiteCourseIds"))));
    dependencies.removeAll(courses.keySet());
    many(tx, RegistrationDemoRules.collection("courses", uid), dependencies).forEach((id, d) -> courses.put(id, d.getData()));
    Set < String > passed = new HashSet < > ();
    for (var r: query(tx, db.collection("study_results").whereEqualTo("studentId", uid)))
      if ("published".equals(text(r, "publicationStatus")) && "passed".equals(text(r, "resultStatus"))) passed.add(text(r, "courseId"));
    Map < String, List < Lesson >> lessons = new HashMap < > ();
    for (var l: query(tx, collection("lessons", uid).whereEqualTo("termId", termId))) {
      if ("cancelled".equals(text(l, "status"))) continue;
      String date = text(l, "lessonDate");
      int shift = integer(l.get("shift"), 0);
      if (!date.matches("\\d{4}-\\d{2}-\\d{2}") || shift < 1 || shift > 4) continue;
      lessons.computeIfAbsent(text(l, "sectionId"), k -> new ArrayList < > ()).add(new Lesson(l.getId(), date, shift, text(l, "room"), text(l, "deliveryMode")));
    }
    lessons.values().forEach(ls -> ls.sort(Comparator.comparing(Lesson::date).thenComparingInt(Lesson::shift)));
    return new Snapshot(profile, term, sections, enrollments, courses, reqs, passed, lessons, policy(term));
  }
  public Page page(UserResponse user, String selected) {
    student(user);
    Instant actualNow = Instant.now();
    List < Term > terms = new ArrayList < > ();
    for (var t: query(null, collection("academic_terms", user.uid())))
      if (RegistrationDemoRules.access(t.getId(), t.getData(), user.uid())) terms.add(new Term(t.getId(), text(t, "name"), text(t, "academicYear"), integer(t.get("semester"), 1)));
    terms.sort(Comparator.comparing(Term::academicYear).thenComparingInt(Term::semester).reversed());
    if (terms.isEmpty()) return new Page(terms, "", new com.mybav.be.dto.RegistrationResponse.Policy("closed", null, null, "", "", "", ""), 0, 0, List.of());
    if (selected == null || selected.isBlank()) {
      selected = terms.getFirst().id();
      for (var t: query(null, collection("academic_terms", user.uid()))) {
        if (!RegistrationDemoRules.access(t.getId(), t.getData(), user.uid())) continue;
        Instant now = RegistrationDemoRules.now(t.getId(), t.getData(), user.uid(), actualNow);
        var p = policy(t);
        if (!"closed".equals(p.phase(now))) {
          selected = t.getId();
          break;
        }
        Instant first = instant(t.get("startDate")), last = instant(t.get("endDate"));
        if (first != null && last != null && !now.isBefore(first) && !now.isAfter(last)) selected = t.getId();
      }
    }
    id(selected);
    allocation.ensure(user.uid(), selected);
    var s = load(null, user.uid(), selected);
    Instant now = RegistrationDemoRules.now(s.term().getId(), s.term().getData(), user.uid(), actualNow);
    String phase = s.policy().phase(now);
    List < Section > output = new ArrayList < > ();
    Set < String > teachers = new HashSet < > ();
    s.sections().values().forEach(v -> teachers.add(text(v, "lecturerId")));
    var lecturers = many(null, "users", teachers);
    var profiles = many(null, "staff_profiles", teachers);
    for (var section: s.sections().values()) {
      String cid = text(section, "courseId");
      var mine = own(s, section.getId());
      if (!s.requirements().containsKey(cid) && mine == null) continue;
      if ("draft".equals(text(section, "status")) && mine == null) continue;
      String status = "cancelled".equals(text(section, "status")) ? "cancelled" : mine == null ? "" : text(mine, "status");
      String response = mine == null ? "" : text(mine, "continuationResponse");
      if (mine != null && expired(s, mine, now)) {
        status = "withdrawn";
        response = "expired";
      }
      var roster = query(null, collection("enrollments", user.uid()).whereEqualTo("sectionId", section.getId()));
      int count = occupancy(s, roster, now);
      String block = failure(s, section, count, now);
      var course = s.courses().getOrDefault(cid, Map.of());
      var req = s.requirements().getOrDefault(cid, Map.of());
      String teacher = text(section, "lecturerId");
      var teacherDoc = lecturers.get(teacher);
      var staff = profiles.get(teacher);
      output.add(new Section(section.getId(), text(section, "sectionCode"), cid, nonempty(text(course, "courseCode"), cid),
        nonempty(text(course, "name"), cid), nonempty(text(course, "nameEn"), text(req, "nameEn")), credits(s, cid),
        nonempty(text(req, "requirementType"), "required"), rounds(section.get("teachingRounds")), teacherDoc == null ? "" : text(teacherDoc, "fullName"),
        DisplayLanguage.field(staff, "department", "departmentEn"), staff == null ? "" : text(staff, "publicEmail"), text(course, "description"), text(course, "descriptionEn"), count, capacity(s, section, now),
        s.lessons().getOrDefault(section.getId(), List.of()), mine == null ? "" : mine.getId(), status, response, block, block.isEmpty(),
        mine != null && canWithdraw(s, mine, now), mine != null && "trial".equals(status) && "pending".equals(response) && s.policy().feedback().contains(now), prerequisites(s, cid), conflicts(s, section, now)));
    }
    output.sort(Comparator.comparing(Section::courseCode).thenComparing(Section::sectionCode));
    int current = selectedCredits(s, now);
    var p = s.policy();
    return new Page(terms, selected, new com.mybav.be.dto.RegistrationResponse.Policy(phase, p.min(), p.max(), iso(p.trial().last()), iso(p.supplemental().last()), iso(p.feedback().first()), iso(p.feedback().last())),
      current, p.min() == null ? 0 : Math.max(0, p.min() - current), output,
      s.enrollments().stream().filter(e -> selectedTerm(e, s.term().getId()) && !text(e, "allocationOutcome").isEmpty()).map(e -> new Allocation(e.getId(), text(e, "sectionId"), text(e, "allocationOutcome"), Boolean.TRUE.equals(e.getBoolean("allocationLottery")), text(e, "allocationRunId"))).toList());
  }
  public Result command(UserResponse user, Command command) {
    student(user);
    if (command == null || command.sectionId() == null || !Set.of("register", "withdraw", "respond").contains(command.action() == null ? "" : command.action())) throw new Rejected("INVALID_REQUEST");
    id(command.sectionId());
    var sr = collection("class_sections", user.uid()).document(command.sectionId());
    var outer = doc(null, sr);
    if (!outer.exists()) throw new Rejected("SECTION_MISSING");
    String termId = text(outer, "termId");
    id(termId);
    allocation.ensure(user.uid(), termId);
    try {
      return db.runTransaction(tx -> {
        var s = load(tx, user.uid(), termId);Instant now = RegistrationDemoRules.now(s.term().getId(), s.term().getData(), user.uid(), Instant.now());
        var section = s.sections().get(command.sectionId());
        if (section == null) throw new Rejected("SECTION_MISSING");
        var mine = own(s, section.getId());
        if (command.action().equals("register") && mine != null && holds(s, mine, now)) return new Result("ALREADY_REGISTERED");
        Map < String,
        Object > change = new HashMap < > ();String result;DocumentReference er;
        if (command.action().equals("register")) {
          var roster = query(tx, collection("enrollments", user.uid()).whereEqualTo("sectionId", section.getId()));
          String failure = failure(s, section, occupancy(s, roster, now), now);
          if (!failure.isEmpty()) throw new Rejected(failure);
          // A cancelled/completed section or missing lecturer must never become a writable registration.
          if (text(section, "lecturerId").isEmpty()) throw new Rejected("LECTURER_UNAVAILABLE");
          var teacher = doc(tx, db.collection("users").document(text(section, "lecturerId")));
          if (!teacher.exists() || !"lecturer".equals(text(teacher, "role")) || !Boolean.TRUE.equals(teacher.getBoolean("isActive"))) throw new Rejected("LECTURER_UNAVAILABLE");
          er = mine == null ? collection("enrollments", user.uid()).document(enrollmentId(user.uid(), section.getId())) : mine.getReference();
          if (mine == null) {
            var collision = doc(tx, er);
            if (collision.exists()) throw new Rejected("REGISTRATION_CONFLICT");
          }
          boolean trial = "trial".equals(s.policy().phase(now));
          change.putAll(Map.of("studentId", user.uid(), "sectionId", section.getId(), "courseId", text(section, "courseId"), "termId", termId,
            "registrationPhase", trial ? "trial" : "supplemental", "status", trial ? "trial" : "official", "continuationResponse", trial ? "pending" : "not_required",
            "credits", credits(s, text(section, "courseId")), "createdAt", Timestamp.now(), "updatedAt", Timestamp.now()));
          change.put("respondedAt", null);
          change.put("officialAt", trial ? null : Timestamp.now());
          change.put("continuationDeadlineAt", trial ? Timestamp.ofTimeSecondsAndNanos(s.policy().feedback().last().getEpochSecond(), s.policy().feedback().last().getNano()) : null);
          result = trial ? "TRIAL_REGISTERED" : "REGISTERED";
        } else {
          if (mine == null) throw new Rejected("ENROLLMENT_MISSING");
          er = mine.getReference();
          if (command.action().equals("withdraw")) {
            if ("withdrawn".equals(text(mine, "status"))) return new Result("WITHDRAWN");
            if (!canWithdraw(s, mine, now)) throw new Rejected("WITHDRAWAL_CLOSED");
            change.put("status", "withdrawn");
            change.put("continuationResponse", "stop");
            result = "WITHDRAWN";
          } else {
            if (command.continueStudying() == null) throw new Rejected("INVALID_REQUEST");
            String desired = command.continueStudying() ? "continue" : "stop";
            if (desired.equals(text(mine, "continuationResponse"))) return new Result("RESPONSE_SAVED");
            if (!"trial".equals(text(mine, "status")) || !"pending".equals(text(mine, "continuationResponse")) || !s.policy().feedback().contains(now)) throw new Rejected("FEEDBACK_CLOSED");
            change.put("continuationResponse", desired);
            change.put("status", command.continueStudying() ? "pending_allocation" : "withdrawn");
            if (!command.continueStudying()) {
              String reason = command.reason() == null ? "not_specified" : command.reason();
              if (!Set.of("not_suitable", "schedule_conflict", "other", "not_specified").contains(reason)) throw new Rejected("INVALID_REQUEST");
              String reasonText = command.reasonText() == null ? "" : command.reasonText().trim();
              if (reasonText.length() > 1000 || ("other".equals(reason) && reasonText.isEmpty())) throw new Rejected("INVALID_REQUEST");
              change.put("continuationReason", reason);
              change.put("continuationReasonText", "other".equals(reason) ? reasonText : "");
            }
            change.put("respondedAt", Timestamp.now());
            result = "RESPONSE_SAVED";
          }
          change.put("updatedAt", Timestamp.now());
        }
        // All reads precede writes. Shared documents serialize last-seat and same-student concurrent requests.
        if (RegistrationDemoRules.scenario(user.uid()).isPresent()) {
          change.put("registrationDemo", true);
          change.put("demoOwnerUid", user.uid());
        }
        if (mine == null) tx.create(er, change);
        else tx.update(er, change);
        tx.update(sr, Map.of("registrationRevision", FieldValue.increment(1), "updatedAt", FieldValue.serverTimestamp()));
        tx.update(s.student().getReference(), Map.of("registrationRevision", FieldValue.increment(1)));
        return new Result(result);
      }).get(50, TimeUnit.SECONDS);
    } catch (Exception e) {
      Throwable t = e;
      while (t != null) {
        if (t instanceof Rejected r) throw r;
        t = t.getCause();
      }
      if (e instanceof InterruptedException) Thread.currentThread().interrupt();
      throw new IllegalStateException(e);
    }
  }
  public void expirePending() {
    for (var e: query(null, db.collection("enrollments").whereEqualTo("continuationResponse", "pending"))) {
      String sectionId = text(e, "sectionId"), termId = text(e, "termId"), uid = text(e, "studentId");
      if (sectionId.isEmpty() || termId.isEmpty() || uid.isEmpty()) continue;
      read(db.runTransaction(tx -> {
        var current = doc(tx, e.getReference());
        var term = doc(tx, db.collection("academic_terms").document(termId));
        var sr = db.collection("class_sections").document(sectionId);
        var pr = db.collection("student_profiles").document(uid);
        var section = doc(tx, sr);
        var profile = doc(tx, pr);
        var p = policy(term);Instant end = p.feedback().last();
        if (current.exists() && "trial".equals(text(current, "status")) && "pending".equals(text(current, "continuationResponse")) && end != null && !Instant.now().isBefore(end)) {
          tx.update(current.getReference(), Map.of("status", "withdrawn", "continuationResponse", "expired", "expiredAt", Timestamp.now(), "updatedAt", Timestamp.now()));
          if (section.exists()) tx.update(sr, Map.of("registrationRevision", FieldValue.increment(1)));
          if (profile.exists()) tx.update(pr, Map.of("registrationRevision", FieldValue.increment(1)));
        }
        return true;
      }));
    }
  }
  private static List < Prerequisite > prerequisites(Snapshot s, String courseId) {
    var course = s.courses().getOrDefault(courseId, Map.of());
    var out = new ArrayList < Prerequisite > ();
    for (String id: strings(course.get("prerequisiteCourseIds"))) {
      var c = s.courses().getOrDefault(id, Map.of());
      out.add(new Prerequisite(id, nonempty(text(c, "courseCode"), id), nonempty(text(c, "name"), id), nonempty(text(c, "nameEn"), text(c, "name")), integer(c.get("credits"), 0), s.passed().contains(id)));
    }
    return out;
  }
  private static List < Conflict > conflicts(Snapshot s, DocumentSnapshot incoming, Instant now) {
    var out = new ArrayList < Conflict > ();
    Set < String > seen = new HashSet < > ();
    Set < Slot > requested = new HashSet < > (slots(s, incoming.getId()));
    for (var enrollment: s.enrollments()) {
      String id = text(enrollment, "sectionId");
      if (!s.term().getId().equals(text(enrollment, "termId")) || !holds(s, enrollment, now) || text(incoming, "courseId").equals(text(enrollment, "courseId")) || !seen.add(id)) continue;
      var section = s.sections().get(id);
      if (section == null) continue;
      var overlap = s.lessons().getOrDefault(id, List.of()).stream().filter(l -> requested.contains(new Slot(l.date(), l.shift()))).toList();
      if (overlap.isEmpty()) continue;
      var course = s.courses().getOrDefault(text(section, "courseId"), Map.of());
      out.add(new Conflict(id, text(section, "sectionCode"), text(course, "name"), nonempty(text(course, "nameEn"), text(course, "name")), overlap));
    }
    return out;
  }
  private String failure(Snapshot s, DocumentSnapshot section, int count, Instant now) {
    String cid = text(section, "courseId");
    var c = s.courses().getOrDefault(cid, Map.of());
    Instant allocationEnd = s.policy().feedback().last();
    if (s.policy().enabled() && allocationEnd != null && !now.isBefore(allocationEnd)) {
      if (!RegistrationAllocationService.completed(section, allocationEnd)) return "ALLOCATION_PENDING";
      if (s.enrollments().stream().anyMatch(e -> section.getId().equals(text(e, "sectionId")) && Set.of("lost", "cancelled").contains(text(e, "allocationOutcome")))) return "ALLOCATION_LOST_CLASS";
    }
    for (var e: s.enrollments())
      if (s.term().getId().equals(text(e, "termId")) && holds(s, e, now) &&
        (!s.sections().containsKey(text(e, "sectionId")) || slots(s, text(e, "sectionId")).isEmpty())) return "SCHEDULE_UNAVAILABLE";
    boolean duplicate = s.enrollments().stream().anyMatch(e -> text(e, "termId").equals(s.term().getId()) && text(e, "courseId").equals(cid) && holds(s, e, now));
    boolean conflict = false;
    var slots = slots(s, section.getId());
    for (var e: s.enrollments())
      if (s.term().getId().equals(text(e, "termId")) && holds(s, e, now) && RegistrationRules.conflicts(slots, slots(s, text(e, "sectionId")))) {
        conflict = true;
        break;
      }
    Instant classEnd = instant(section.get("endDate"));
    boolean ready = !slots.isEmpty() && slots.stream().allMatch(v -> {
      try {
        LocalDate.parse(v.date());
        return true;
      } catch (Exception ex) {
        return false;
      }
    });
    if ("trial".equals(s.policy().phase(now)) && ready) {
      LocalDate first = slots.stream().map(v -> LocalDate.parse(v.date())).min(LocalDate::compareTo).orElseThrow();
      if (!now.isBefore(first.plusDays(7).atStartOfDay(ZONE).toInstant())) return "TRIAL_ENDED";
    }
    return RegistrationRules.failure(s.requirements().containsKey(cid), Boolean.TRUE.equals(c.get("isActive")), "open".equals(text(section, "status")) && classEnd != null && now.isBefore(classEnd), ready,
      s.passed().containsAll(strings(c.get("prerequisiteCourseIds"))), s.passed().contains(cid), s.policy().allowPassedRetake(), duplicate, conflict,
      selectedCredits(s, now), credits(s, cid), s.policy().max() == null ? 0 : s.policy().max(), count, capacity(s, section, now), s.policy().phase(now));
  }
  private static boolean selectedTerm(DocumentSnapshot e, String term) {
    return term.equals(text(e, "termId"));
  }
  private static DocumentSnapshot own(Snapshot s, String section) {
    return s.enrollments().stream().filter(e -> section.equals(text(e, "sectionId")))
      .max(Comparator.comparing(e -> HOLDS.contains(text(e, "status")) ? 1 : 0)).orElse(null);
  }
  private static boolean expired(Snapshot s, DocumentSnapshot e, Instant now) {
    return "trial".equals(text(e, "status")) && "pending".equals(text(e, "continuationResponse")) && s.policy().feedback().last() != null && !now.isBefore(s.policy().feedback().last());
  }
  private static boolean holds(Snapshot s, DocumentSnapshot e, Instant now) {
    var section = s.sections().get(text(e, "sectionId"));
    return HOLDS.contains(text(e, "status")) && !expired(s, e, now) && (section == null || !"cancelled".equals(text(section, "status")));
  }
  private static int selectedCredits(Snapshot s, Instant now) {
    Map < String, Integer > unique = new HashMap < > ();
    for (var e: s.enrollments())
      if (s.term().getId().equals(text(e, "termId")) && holds(s, e, now)) unique.putIfAbsent(text(e, "courseId"), credits(s, text(e, "courseId")));
    return unique.values().stream().mapToInt(Integer::intValue).sum();
  }
  private static int credits(Snapshot s, String cid) {
    var c = s.courses().getOrDefault(cid, Map.of());
    return integer(c.get("credits"), integer(s.requirements().getOrDefault(cid, Map.of()).get("credits"), 0));
  }
  private static int capacity(Snapshot s, DocumentSnapshot section, Instant now) {
    return "trial".equals(s.policy().phase(now)) ? integer(section.get("trialCapacity"), integer(section.get("capacity"), 0)) : integer(section.get("capacity"), 0);
  }
  private static int occupancy(Snapshot s, List < DocumentSnapshot > roster, Instant now) {
    Set < String > ids = new HashSet < > ();
    for (var e: roster)
      if (holds(s, e, now)) ids.add(text(e, "studentId"));
    return ids.size();
  }
  private static List < Slot > slots(Snapshot s, String section) {
    return s.lessons().getOrDefault(section, List.of()).stream().map(l -> new Slot(l.date(), l.shift())).toList();
  }
  private static boolean canWithdraw(Snapshot s, DocumentSnapshot e, Instant now) {
    if (!HOLDS.contains(text(e, "status")) || "pending_allocation".equals(text(e, "status")) || expired(s, e, now)) return false;
    String phase = s.policy().phase(now);
    if (!Set.of("trial").contains(phase) || !phase.equals(text(e, "registrationPhase"))) return false;
    var section = s.sections().get(text(e, "sectionId"));
    if (section == null || !"open".equals(text(section, "status"))) return false;
    var lessons = s.lessons().getOrDefault(section.getId(), List.of());
    if (lessons.isEmpty()) return false;
    try {
      var first = lessons.getFirst();
      LocalTime time =
        switch (first.shift()) {
        case 1 -> LocalTime.of(7, 30);
        case 2 -> LocalTime.of(9, 45);
        case 3 -> LocalTime.of(13, 0);
        default -> LocalTime.of(15, 15);
        };
      return now.isBefore(LocalDate.parse(first.date()).atTime(time).atZone(ZONE).toInstant());
    } catch (Exception ignored) {
      return false;
    }
  }
  public static RegistrationRules.Policy policy(DocumentSnapshot term) {
    Map < String, Object > m = term.exists() && term.get("registration") instanceof Map < ? , ? > raw ? cast(raw) : Map.of();
    return new RegistrationRules.Policy(Boolean.TRUE.equals(m.get("enabled")), nullableInt(m.get("minCredits")), nullableInt(m.get("maxCredits")),
      new Window(instant(m.get("trialOpensAt")), instant(m.get("trialClosesAt"))), new Window(instant(m.get("feedbackOpensAt")), instant(m.get("feedbackClosesAt"))),
      new Window(instant(m.get("supplementalOpensAt")), instant(m.get("supplementalClosesAt"))), Boolean.TRUE.equals(m.get("allowPassedRetake")));
  }
  @SuppressWarnings("unchecked") private static Map < String, Object > cast(Map < ? , ? > m) {
    return (Map < String, Object > ) m;
  }
  @SuppressWarnings("unchecked") private static List < Map < String, Object >> maps(Object v) {
    return v instanceof List < ? > l ? l.stream().filter(x -> x instanceof Map).map(x -> (Map < String, Object > ) x).toList() : List.of();
  }
  private static List < String > strings(Object v) {
    return v instanceof List < ? > l ? l.stream().filter(x -> x instanceof String).map(x -> (String) x).toList() : List.of();
  }
  private static List < Integer > rounds(Object v) {
    return v instanceof List < ? > l ? l.stream().filter(x -> x instanceof Number).map(x -> ((Number) x).intValue()).toList() : List.of();
  }
  private static String text(DocumentSnapshot d, String key) {
    return d.exists() ? text(d.getData(), key) : "";
  }
  private static String text(Map < String, Object > m, String key) {
    return m.get(key) instanceof String s ? s.trim() : "";
  }
  private static int integer(Object v, int fallback) {
    return v instanceof Number n ? n.intValue() : fallback;
  }
  private static Integer nullableInt(Object v) {
    return v instanceof Number n ? n.intValue() : null;
  }
  private static Instant instant(Object v) {
    return v instanceof Timestamp t ? t.toDate().toInstant() : null;
  }
  private static String iso(Instant i) {
    return i == null ? "" : i.toString();
  }
  private static String nonempty(String s, String fallback) {
    return s.isEmpty() ? fallback : s;
  }
  private static void id(String id) {
    if (id == null || id.isBlank() || id.contains("/") || id.length() > 180) throw new Rejected("INVALID_REQUEST");
  }
  private static String enrollmentId(String uid, String section) {
    try {
      return "reg_" + HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest((uid + "\u0000" + section).getBytes(StandardCharsets.UTF_8)));
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }
}