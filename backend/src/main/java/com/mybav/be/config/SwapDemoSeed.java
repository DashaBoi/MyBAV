package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.dto.SwapDto.NewPost;
import com.mybav.be.service.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Uses the normal swap service to publish two scenarios on existing demo accounts. */
@Component
@Profile("seed-swap-demo")
public class SwapDemoSeed implements CommandLineRunner {
  private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
  private final FirebaseApp app;
  private final SwapService swaps;
  private final boolean apply, reset;
  public SwapDemoSeed(FirebaseApp app, SwapService swaps, @Value("${mybav.swap-demo.apply:false}") boolean apply, @Value("${mybav.swap-demo.reset:false}") boolean reset) {
    this.app = app;
    this.swaps = swaps;
    this.apply = apply;
    this.reset = reset;
  }
  private record Write(DocumentReference ref, Map < String, Object > fields) {}
  private static String s(DocumentSnapshot d, String key) {
    return d != null && d.exists() && d.get(key) instanceof String v ? v : "";
  }
  private static Timestamp time(Instant i) {
    return Timestamp.ofTimeSecondsAndNanos(i.getEpochSecond(), i.getNano());
  }
  private static Timestamp date(LocalDate d) {
    return time(d.atStartOfDay(ZONE).toInstant());
  }
  private static String hash(String s) throws Exception {
    return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
  }
  private static String enrollment(String uid, String section) throws Exception {
    return "reg_" + hash(uid + "\0" + section);
  }
  private static Map < String, Object > fields(Map < String, Object > data, String run) {
    var out = new HashMap < > (data);
    out.put("swapDemoFixture", true);
    out.put("swapDemoRun", run);
    out.put("updatedAt", FieldValue.serverTimestamp());
    return out;
  }
  private static void owned(DocumentSnapshot d) {
    if (d.exists() && !Boolean.TRUE.equals(d.getBoolean("swapDemoFixture"))) throw new IllegalStateException("Refusing to overwrite non-fixture document: " + d.getReference().getPath());
  }
  private static void ownedEnrollment(DocumentSnapshot d) {
    if (d.exists() && !SwapDemoFixtures.belongs(s(d, "studentId"), s(d, "sectionId"), s(d, "termId"))) throw new IllegalStateException("Enrollment belongs to someone else: " + d.getId());
  }
  private static Set < String > requirements(DocumentSnapshot plan) {
    var out = new HashSet < String > ();
    if (plan.exists() && plan.get("courseRequirements") instanceof List < ? > list)
      for (var raw: list)
        if (raw instanceof Map < ? , ? > m && m.get("courseId") instanceof String id) out.add(id);
    return out;
  }
  @Override public void run(String...args) throws Exception {
    var db = FirestoreClient.getFirestore(app);
    if (!"mybav-7d5fb".equals(db.getOptions().getProjectId())) throw new IllegalStateException("Expected Firebase project mybav-7d5fb");
    var users = new HashMap < String,
      UserResponse > ();
    var profiles = new HashMap < String,
      DocumentSnapshot > ();
    Set < String > common = null;
    for (String uid: List.of(SwapDemoFixtures.A, SwapDemoFixtures.B)) {
      var account = db.collection("users").document(uid).get().get(30, TimeUnit.SECONDS);
      var profile = db.collection("student_profiles").document(uid).get().get(30, TimeUnit.SECONDS);
      if (!account.exists() || !profile.exists() || !"student".equals(s(account, "role")) || !Boolean.TRUE.equals(account.getBoolean("isActive")) || !Boolean.TRUE.equals(account.getBoolean("registrationDemo"))) throw new IllegalStateException("Create the registration demo accounts first: " + uid);
      var auth = FirebaseAuth.getInstance(app).getUser(uid);
      if (auth.isDisabled() || !s(account, "email").equalsIgnoreCase(auth.getEmail())) throw new IllegalStateException("Demo Auth account is disabled or inconsistent");
      users.put(uid, new UserResponse(uid, s(account, "fullName"), s(account, "email"), "student"));
      profiles.put(uid, profile);
      var curriculum = db.collection("curricula").document(s(profile, "curriculumId")).get().get(30, TimeUnit.SECONDS);
      var ids = requirements(curriculum);
      if (common == null) common = new HashSet < > (ids);
      else common.retainAll(ids);
      System.out.println("SWAP STUDENT | " + s(account, "fullName") + " | " + s(account, "email"));
    }
    var markerRef = db.collection("demo_fixtures").document(SwapDemoFixtures.MARKER);
    var marker = markerRef.get().get(30, TimeUnit.SECONDS);
    owned(marker);
    if (marker.exists() && !reset && "ready".equals(s(marker, "state"))) {
      System.out.println("READY: fixture already exists; no changes. Use Setup-SwapDemo.ps1 -Reset for a fresh run.");
      return;
    }
    String run = marker.exists() && !reset ? s(marker, "runId") : UUID.randomUUID().toString();
    if (run.isBlank()) throw new IllegalStateException("Missing fixture generation");
    if (marker.exists() && !reset && "prepared".equals(s(marker, "state"))) {
      if (!apply) {
        System.out.println("PREVIEW: prepared fixture will resume publishing.");
        return;
      }
      publish(db, markerRef, users.get(SwapDemoFixtures.A), run);
      return;
    }
    LocalDate monday = SwapDemoFixtures.firstMonday(LocalDate.now(ZONE));
    int year = monday.getMonthValue() >= 8 ? monday.getYear() : monday.getYear() - 1;
    int semester = monday.getMonthValue() >= 8 ? 1 : monday.getMonthValue() == 7 ? 3 : 2;
    var courses = new HashMap < String,
      DocumentSnapshot > ();
    for (String id: Objects.requireNonNull(common)) {
      var course = db.collection("courses").document(id).get().get(30, TimeUnit.SECONDS);
      if (!course.exists()) continue;
      String code = s(course, "courseCode").isBlank() ? course.getId() : s(course, "courseCode");
      String base;
      try {
        base = RegistrationReferenceData.baseCourse(code);
      } catch (IllegalArgumentException ignored) {
        continue;
      }
      if (!Set.of("IS22", "LAW01", "IS21").contains(base)) continue;
      if (!Boolean.TRUE.equals(course.getBoolean("isActive")) || (course.get("prerequisiteCourseIds") instanceof List < ? > prereqs && !prereqs.isEmpty())) throw new IllegalStateException("Need active demo courses without prerequisites: " + base);
      if (!(course.get("credits") instanceof Number credits) || credits.intValue() <= 0) throw new IllegalStateException("Invalid course credits: " + base);
      if (courses.putIfAbsent(base, course) != null) throw new IllegalStateException("Duplicate source course: " + base);
    }
    if (courses.size() != 3) throw new IllegalStateException("Run the latest registration demo seed first; both curricula need IS22, LAW01 and IS21");
    var teachers = db.collection("users").whereEqualTo("role", "lecturer").get().get(30, TimeUnit.SECONDS).getDocuments();
    var plan = new ArrayList < Write > ();
    var remove = new LinkedHashMap < String,
      DocumentReference > ();
    var term = db.collection("academic_terms").document(SwapDemoFixtures.TERM);
    owned(term.get().get(30, TimeUnit.SECONDS));
    plan.add(new Write(term, fields(Map.of("name", "Tình huống đổi lớp", "academicYear", year + "-" + (year + 1), "semester", semester, "startDate", date(monday), "endDate", date(monday.plusWeeks(8)), "registration", Map.of("enabled", false), "registrationDemo", true), run)));
    Set < String > initialEnrollmentIds = new HashSet < > ();
    for (var section: SwapDemoFixtures.CLASSES) {
      String key = RegistrationReferenceData.teacherKey(section.course(), section.number() - 1);
      String expected = RegistrationReferenceData.TEACHERS.stream().filter(t -> t.key().equals(key)).findFirst().orElseThrow().name();
      var matches = teachers.stream().filter(t -> Boolean.TRUE.equals(t.getBoolean("isActive")) && RegistrationLecturerAccounts.normalizedName(s(t, "fullName")).equals(RegistrationLecturerAccounts.normalizedName(expected))).toList();
      if (matches.size() != 1) throw new IllegalStateException("Need exactly one active lecturer: " + expected);
      String teacher = matches.getFirst().getId();
      var course = courses.get(section.course());
      var ref = db.collection("class_sections").document(section.id());
      owned(ref.get().get(30, TimeUnit.SECONDS));
      String code = RegistrationReferenceData.sectionCode(year, semester, section.course(), section.number());
      String room = (section.course().equals("IS22") ? "D3.20" : section.course().equals("LAW01") ? "D3.30" : "D3.40") + section.number();
      plan.add(new Write(ref, fields(Map.of("sectionCode", code, "courseId", course.getId(), "termId", SwapDemoFixtures.TERM, "lecturerId", teacher, "status", "closed", "capacity", 40, "teachingRounds", List.of(1), "startDate", date(monday), "endDate", date(monday.plusWeeks(8))), run)));
      for (var slot: SwapDemoFixtures.slots(section, monday)) {
        var lesson = db.collection("lessons").document(section.id() + "-" + slot.date());
        owned(lesson.get().get(30, TimeUnit.SECONDS));
        plan.add(new Write(lesson, fields(Map.of("sectionId", section.id(), "termId", SwapDemoFixtures.TERM, "courseId", course.getId(), "lecturerId", teacher, "lessonDate", slot.date(), "shift", slot.shift(), "room", room, "deliveryMode", "offline", "status", "scheduled"), run)));
      }
      var er = db.collection("enrollments").document(enrollment(section.initialStudent(), section.id()));
      ownedEnrollment(er.get().get(30, TimeUnit.SECONDS));
      initialEnrollmentIds.add(er.getId());
      var data = fields(Map.of("studentId", section.initialStudent(), "sectionId", section.id(), "termId", SwapDemoFixtures.TERM, "courseId", course.getId(), "credits", course.get("credits"), "status", "official", "registrationPhase", "swap_demo", "continuationResponse", "not_required", "createdAt", Timestamp.now()), run);
      data.put("officialAt", Timestamp.now());
      plan.add(new Write(er, data));
      // A real user must never be silently removed from a fixture roster.
      for (var e: db.collection("enrollments").whereEqualTo("sectionId", section.id()).get().get(30, TimeUnit.SECONDS).getDocuments()) {
        ownedEnrollment(e);
        if (!reset) throw new IllegalStateException("Fixture enrollments already exist. Run with -Reset.");
        if (!initialEnrollmentIds.contains(e.getId())) remove.put(e.getReference().getPath(), e.getReference());
      }
    }
    // Reset only posts/requests that use these exact fixture sections and users.
    for (String uid: SwapDemoFixtures.students()) {
      for (var post: db.collection("swap_posts").whereEqualTo("ownerId", uid).get().get(30, TimeUnit.SECONDS).getDocuments()) {
        if (!SwapDemoFixtures.TERM.equals(s(post, "termId"))) continue;
        if (!SwapDemoFixtures.sectionIds().containsAll(List.of(s(post, "fromSectionId"), s(post, "toSectionId")))) throw new IllegalStateException("Unexpected post in fixture term");
        if (!reset) throw new IllegalStateException("Fixture posts exist. Run with -Reset.");
        remove.put(post.getReference().getPath(), post.getReference());
      }
      for (var request: db.collection("swap_requests").whereArrayContains("participantIds", uid).get().get(30, TimeUnit.SECONDS).getDocuments()) {
        if (!SwapDemoFixtures.sectionIds().contains(s(request, "fromSectionId")) && !SwapDemoFixtures.sectionIds().contains(s(request, "toSectionId"))) continue;
        if (!SwapDemoFixtures.students().containsAll(List.of(s(request, "ownerId"), s(request, "proposerId"))) || !SwapDemoFixtures.sectionIds().containsAll(List.of(s(request, "fromSectionId"), s(request, "toSectionId")))) throw new IllegalStateException("Unexpected participant or class in fixture request");
        if (!reset) throw new IllegalStateException("Fixture requests exist. Run with -Reset.");
        remove.put(request.getReference().getPath(), request.getReference());
      }
    }
    plan.add(new Write(markerRef, fields(Map.of("runId", run, "state", "prepared", "firstMonday", monday.toString()), run)));
    var paths = plan.stream().map(w -> w.ref().getPath()).collect(java.util.stream.Collectors.toSet());
    remove.keySet().removeAll(paths);
    if (plan.size() + remove.size() + 2 > 450) throw new IllegalStateException("Fixture exceeds safe batch size");
    System.out.println("SWAP PLAN: " + plan.size() + " fixture documents; first week " + monday + ". Registration demo phase data and passwords remain unchanged.");
    if (!apply) {
      System.out.println("PREVIEW ONLY. Add --mybav.swap-demo.apply=true");
      return;
    }
    var batch = db.batch();
    for (var deletion: remove.values()) batch.delete(deletion);
    for (var write: plan) batch.set(write.ref(), write.fields());
    for (var profile: profiles.values()) batch.update(profile.getReference(), "registrationRevision", FieldValue.increment(1));
    batch.commit().get(60, TimeUnit.SECONDS);
    publish(db, markerRef, users.get(SwapDemoFixtures.A), run);
  }
  private void publish(Firestore db, DocumentReference marker, UserResponse owner, String run) throws Exception {
    var ok = swaps.post(owner, new NewPost("swap-demo-is22-01", "swap-demo-is22-02", "fixture-ok-" + run));
    var blocked = swaps.post(owner, new NewPost("swap-demo-law01-01", "swap-demo-law01-02", "fixture-conflict-" + run));
    var b = db.collection("users").document(SwapDemoFixtures.B).get().get(30, TimeUnit.SECONDS);
    var page = swaps.page(new UserResponse(b.getId(), s(b, "fullName"), s(b, "email"), "student"));
    var allowed = page.posts().stream().filter(p -> p.id().equals(ok.id())).findFirst().orElseThrow();
    var conflict = page.posts().stream().filter(p -> p.id().equals(blocked.id())).findFirst().orElseThrow();
    if (!allowed.canPropose() || !"SCHEDULE_CONFLICT".equals(conflict.reason())) throw new IllegalStateException("Fixture eligibility failed: IS22=" + allowed.reason() + "; LAW01=" + conflict.reason() + ". No automatic exchange was performed; inspect demo data and run -Reset.");
    marker.update(Map.of("state", "ready", "successPostId", ok.id(), "conflictPostId", blocked.id(), "updatedAt", Timestamp.now())).get(30, TimeUnit.SECONDS);
    System.out.println("READY: IS22 swap allowed; LAW01 swap blocked by B's IS21 schedule. Open Sàn đổi lớp > Tất cả on account B.");
    System.out.println("Stop and restart backend normally. Use Setup-SwapDemo.ps1 -Reset to repeat or refresh future schedules/posts. No account/password was changed.");
  }
}