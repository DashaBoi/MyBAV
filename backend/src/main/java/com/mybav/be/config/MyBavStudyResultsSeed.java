package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;
import com.google.protobuf.util.JsonFormat;
import com.google.protobuf.Struct;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Explicit local sample import. Never creates Auth accounts, passwords, lessons or attendance. */
@Component
@Profile("seed-study-results")
public class MyBavStudyResultsSeed implements CommandLineRunner {
  private static final String SOURCE = "study-results-sample-v1", CURRICULUM = "sample_jp05_2023_2027_v1";
  private static final List < String > CODES = List.of("26A4040710", "26A4041167", "26A4040716", "26A4041176",
    "26A4041179", "26A4041178", "26A4041194", "26A4041644", "26A4022233", "26A4022672", "26A4022677",
    "26A4022695", "26A4020022", "26A4020452", "26A4020864", "26A4021350");
  private final Firestore db;
  private final boolean apply;
  public MyBavStudyResultsSeed(FirebaseApp app, @Value("${mybav.results.seed.apply:false}") boolean apply) {
    db = FirestoreClient.getFirestore(app);
    this.apply = apply;
  }
  private record Planned(DocumentReference ref, Map < String, Object > body) {}
  private record Student(DocumentSnapshot profile, String code) {}
  @Override public void run(String...args) throws Exception {
    if (!"mybav-7d5fb".equals(db.getOptions().getProjectId())) throw new IllegalStateException("Wrong Firebase project");
    List < Map < String, Object >> courses = readCourses();
    List < Student > students = new ArrayList < > ();
    for (String code: CODES) {
      var docs = db.collection("student_profiles").whereEqualTo("studentCode", code).get().get(30, TimeUnit.SECONDS).getDocuments();
      if (docs.size() != 1) throw new IllegalStateException("Expected exactly one student profile for " + code);
      var p = docs.getFirst();
      var user = db.collection("users").document(p.getId()).get().get(30, TimeUnit.SECONDS);
      if (!"student".equals(user.getString("role"))) throw new IllegalStateException("Invalid student role: " + code);
      students.add(new Student(p, code));
    }
    Map < String, Map < String, Object >> plan = new LinkedHashMap < > ();
    List < Map < String, Object >> requirements = new ArrayList < > ();
    for (var c: courses) {
      String id = (String) c.get("courseId");
      int index = n(c, "semesterIndex");
      // Planned study order comes from the supplied curriculum; actual old schedules are not invented.
      requirements.add(map("courseId", id, "credits", n(c, "credits"), "requirementType", "required",
        "recommendedYear", (index + 1) / 2, "recommendedSemester", (index - 1) % 2 + 1, "countsTowardCredits", true, "nameEn", c.get("nameEn")));
      put(plan, "courses/" + id, map("courseCode", id, "name", c.get("name"), "nameEn", c.get("nameEn"),
        "credits", n(c, "credits"), "department", "Viện Đào tạo quốc tế", "isActive", true, "prerequisiteCourseIds", List.of()));
      if (!Boolean.TRUE.equals(c.get("hasResult"))) continue;
      String term = term(index), section = "hist_" + term + "_" + id;
      for (var student: students) {
        String enrollment = section + "_" + student.code();
        put(plan, "enrollments/" + enrollment, map("studentId", student.profile().getId(), "courseId", id,
          "sectionId", null, "termId", term, "status", "completed", "registrationPhase", "supplemental",
          "continuationResponse", "not_required", "isHistoricalImport", true));
        Map < String, Object > result = new LinkedHashMap < > (c);
        result.keySet().removeAll(Set.of("sequence", "semesterIndex", "hasResult", "name", "nameEn"));
        result.putAll(map("studentId", student.profile().getId(), "sectionId", null, "termId", term,
          "resultStatus", "passed", "publicationStatus", "published", "isSample", !student.code().equals("26A4041167"),
          "publishedAt", Timestamp.now()));
        if (!student.code().equals("26A4041167") && c.get("totalScore") instanceof Number) {
          int bucket = Math.floorMod(Objects.hash(student.code(), id), 7);
          String[] letters = {
            "D",
            "D+",
            "C",
            "C+",
            "B",
            "B+",
            "A"
          };
          double[] scores = {
            4.5,
            5.2,
            6.2,
            6.8,
            7.5,
            8.2,
            9.0
          }, points = {
            1,
            1.5,
            2,
            2.5,
            3,
            3.5,
            4
          };
          result.put("totalScore", scores[bucket]);
          result.put("letterGrade", letters[bucket]);
          result.put("gradePoint", points[bucket]);
        }
        if (!student.code().equals("26A4041167") && id.equals("SPT07A")) {
          @SuppressWarnings("unchecked") var original = (List < Map < String, Object >> ) c.get("componentScores");
          List < Map < String, Object >> components = new ArrayList < > ();
          for (var component: original) {
            var copy = new LinkedHashMap < > (component);
            copy.put("score", 5 + Math.floorMod(Objects.hash(student.code(), component.get("code")), 5));
            copy.put("gradePoint", null);
            components.add(copy);
          }
          result.put("componentScores", components);
        }
        put(plan, "study_results/" + enrollment, result);
      }
    }
    // Import only year/semester names; preserve all existing term dates and current teaching rounds.
    for (int i = 1; i <= 8; i++) put(plan, "academic_terms/" + term(i), map("academicYear", (2023 + (i - 1) / 2) + "-" + (2024 + (i - 1) / 2),
      "semester", (i - 1) % 2 + 1, "name", "Học kỳ " + ((i - 1) % 2 + 1) + ", năm học " + (2023 + (i - 1) / 2) + "-" + (2024 + (i - 1) / 2), "status", i < 7 ? "closed" : "planned"));
    put(plan, "curricula/" + CURRICULUM, map("programCode", "SAMPLE_JP05", "name", "Chương trình mẫu JP05 · 2023–2027",
      "version", SOURCE, "applicableEntryYears", List.of(2023), "requiredCredits", 148,
      "courseRequirements", requirements, "electiveGroups", List.of(), "status", "draft", "isSample", true,
      "notes", "Shared sample for 16 students. 53 unique courses; 148 credits including PE/defence. Not an official graduation requirement."));
    List < Planned > creates = new ArrayList < > ();
    int skipped = 0;
    for (var e: plan.entrySet()) {
      var ref = db.document(e.getKey());
      var existing = ref.get().get(30, TimeUnit.SECONDS);
      if (existing.exists()) {
        if ((e.getKey().startsWith("study_results/") || e.getKey().startsWith("curricula/")) && !SOURCE.equals(existing.getString("seedSource")))
          throw new IllegalStateException("Existing non-sample document; import stopped: " + e.getKey());
        skipped++;
        continue;
      }
      creates.add(new Planned(ref, e.getValue()));
    }
    System.out.printf("Project=%s; apply=%s; students=16; courses=53; results/student=39%n", db.getOptions().getProjectId(), apply);
    System.out.printf("New documents=%d; existing preserved=%d; profile curriculum links to update=%d%n", creates.size(), skipped,
      students.stream().filter(s -> !CURRICULUM.equals(s.profile().getString("curriculumId"))).count());
    System.out.println("Hai Dang: earned=107; GPA4=3.56; GPA10=8.35. Numeric scores are not generated for ungraded courses.");
    if (!apply) {
      System.out.println("PREVIEW ONLY. Add --mybav.results.seed.apply=true to import.");
      return;
    }
    // create() protects existing documents and allows safe reruns after partial import.
    for (int start = 0; start < creates.size(); start += 400) {
      var batch = db.batch();
      for (var p: creates.subList(start, Math.min(start + 400, creates.size()))) batch.create(p.ref(), p.body());
      batch.commit().get(60, TimeUnit.SECONDS);
    }
    var batch = db.batch();
    int links = 0;
    for (var student: students) {
      var p = student.profile();
      if (CURRICULUM.equals(p.getString("curriculumId"))) continue;
      Map < String, Object > update = map("curriculumId", CURRICULUM, "updatedAt", FieldValue.serverTimestamp());
      if (p.get("previousCurriculumId") == null && p.get("curriculumId") != null) update.put("previousCurriculumId", p.get("curriculumId"));
      batch.update(p.getReference(), update, Precondition.updatedAt(p.getUpdateTime()));
      links++;
    }
    if (links > 0) batch.commit().get(60, TimeUnit.SECONDS);
    System.out.println("DONE. Stop backend; restart normally without seed-study-results. No Auth/lesson/attendance changes.");
  }
  private static String term(int index) {
    int y = 2023 + (index - 1) / 2;
    return y + "_" + (y + 1) + "_" + ((index - 1) % 2 + 1);
  }
  private static int n(Map < String, Object > c, String key) {
    return ((Number) c.get(key)).intValue();
  }
  private static Map < String, Object > map(Object...pairs) {
    Map < String, Object > m = new LinkedHashMap < > ();
    for (int i = 0; i < pairs.length; i += 2) m.put((String) pairs[i], pairs[i + 1]);
    return m;
  }
  private static void put(Map < String, Map < String, Object >> plan, String path, Map < String, Object > body) {
    body.put("seedSource", SOURCE);
    body.put("createdAt", Timestamp.now());
    body.put("updatedAt", Timestamp.now());
    plan.put(path, body);
  }
  private static List < Map < String, Object >> readCourses() throws Exception {
    // Protobuf JSON parser ships with Firebase Admin; no Jackson version-specific API/dependency needed.
    String json = new String(new ClassPathResource("mybav-study-results-sample.json").getInputStream().readAllBytes(), StandardCharsets.UTF_8);
    Struct.Builder wrapper = Struct.newBuilder();
    JsonFormat.parser().merge("{\"rows\":" + json + "}", wrapper);
    List < Map < String, Object >> result = new ArrayList < > ();
    for (com.google.protobuf.Value v: wrapper.getFieldsOrThrow("rows").getListValue().getValuesList()) result.add(object(v.getStructValue()));
    return result;
  }
  private static Map < String, Object > object(Struct s) {
    var m = new LinkedHashMap < String,
      Object > ();
    s.getFieldsMap().forEach((k, v) -> m.put(k, value(v)));
    return m;
  }
  private static Object value(com.google.protobuf.Value v) {
    return switch (v.getKindCase()) {
    case STRING_VALUE -> v.getStringValue();
    case NUMBER_VALUE -> v.getNumberValue();
    case BOOL_VALUE -> v.getBoolValue();
    case STRUCT_VALUE -> object(v.getStructValue());
    case LIST_VALUE -> v.getListValue().getValuesList().stream().map(MyBavStudyResultsSeed::value).toList();
    default -> null;
    };
  }
}