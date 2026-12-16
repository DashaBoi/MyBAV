package com.mybav.be.config;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Value;
import java.time.*;
import java.time.temporal.TemporalAdjusters;
import java.util.*;
import java.util.concurrent.TimeUnit;

@Component
@Profile("seed-attendance-history")
public class AttendanceHistorySeed implements CommandLineRunner {
  private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
  private static final LocalTime[] START = {
    LocalTime.of(7, 30),
    LocalTime.of(9, 45),
    LocalTime.of(13, 0),
    LocalTime.of(15, 15)
  };
  private final Firestore db;
  private final boolean apply;
  private final String term;
  public AttendanceHistorySeed(FirebaseApp app,
    @Value("${mybav.history.apply:false}") boolean apply,
    @Value("${mybav.history.term:2026_2027_1}") String term) {
    db = FirestoreClient.getFirestore(app);
    this.apply = apply;
    this.term = term;
  }
  private static String s(DocumentSnapshot d, String k) {
    return Objects.toString(d.get(k), "");
  }
  private static Timestamp at(Instant t) {
    return Timestamp.ofTimeSecondsAndNanos(t.getEpochSecond(), t.getNano());
  }
  @Override public void run(String...args) throws Exception {
    if (!"mybav-7d5fb".equals(db.getOptions().getProjectId())) throw new IllegalStateException("History seed must target mybav-7d5fb");
    LocalDate monday = LocalDate.now(ZONE).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    int eligible = 0, skipped = 0, records = 0;
    for (var l: db.collection("lessons").whereEqualTo("termId", term).get().get(30, TimeUnit.SECONDS).getDocuments()) {
      if ("cancelled".equals(s(l, "status")) || !LocalDate.parse(s(l, "lessonDate")).isBefore(monday)) continue;
      String lessonId = l.getId();
      int n = db.runTransaction(tx -> {
        var fresh = tx.get(l.getReference()).get();
        if (!fresh.exists() || "cancelled".equals(s(fresh, "status")) ||
          !LocalDate.parse(s(fresh, "lessonDate")).isBefore(monday)) return -1;
        var sr = db.collection("attendance_sessions").document(lessonId);
        var session = tx.get(sr).get();
        var existing = tx.get(db.collection("attendance_records").whereEqualTo("lessonId", lessonId).limit(1)).get();
        // Preserve the entire lesson if there is any existing attendance data.
        if (session.exists() || !existing.isEmpty()) return -1;
        var roster = tx.get(db.collection("enrollments").whereEqualTo("sectionId", s(fresh, "sectionId"))).get();
        SortedSet < String > ids = new TreeSet < > ();
        for (var e: roster.getDocuments())
          if (Set.of("official", "trial").contains(s(e, "status"))) ids.add(s(e, "studentId"));
        if (ids.isEmpty()) return -1;
        if (ids.size() > 400) throw new IllegalStateException("History seed supports at most 400 students per lesson");
        if (!apply) return ids.size();
        int shift = ((Number) fresh.get("shift")).intValue();
        Instant start = LocalDate.parse(s(fresh, "lessonDate")).atTime(START[shift - 1]).atZone(ZONE).toInstant();
        Timestamp opened = at(start),
        checked = at(start.plusSeconds(300)),
        closed = at(start.plusSeconds(7200)),
        now = Timestamp.now();
        String teacher = s(fresh, "lecturerId");
        Map < String,
        Object > ss = new HashMap < > ();
        ss.put("lessonId", lessonId);ss.put("createdBy", teacher);ss.put("allowedMethods", List.of());
        ss.put("qrTokenHash", null);ss.put("codeHash", null);ss.put("openedAt", opened);ss.put("closedAt", closed);
        ss.put("status", "closed");ss.put("isSample", true);ss.put("createdAt", now);ss.put("updatedAt", now);
        tx.create(sr, ss);
        for (String uid: ids) {
          Map < String, Object > r = new HashMap < > ();
          r.put("lessonId", lessonId);
          r.put("sectionId", s(fresh, "sectionId"));
          r.put("studentId", uid);
          r.put("sessionId", lessonId);
          r.put("status", "present");
          r.put("checkedInAt", checked);
          r.put("checkInMethod", null);
          r.put("markedBy", teacher);
          r.put("note", "Dữ liệu giả lập lịch sử: toàn bộ sinh viên có mặt.");
          r.put("isSample", true);
          r.put("confirmedAt", closed);
          r.put("confirmedBy", teacher);
          r.put("createdAt", now);
          r.put("updatedAt", now);
          tx.create(db.collection("attendance_records").document(lessonId + "_" + uid), r);
        }
        return ids.size();
      }).get(45, TimeUnit.SECONDS);
      if (n < 0) skipped++;
      else {
        eligible++;
        records += n;
      }
    }
    System.out.printf("Attendance history: project=%s, term=%s, before=%s, apply=%s%n", db.getOptions().getProjectId(), term, monday, apply);
    System.out.printf("%s sessions=%d, records=%d; existing/empty lessons skipped=%d%n", apply ? "CREATED" : "PLANNED", eligible, records, skipped);
    System.out.println(apply ? "DONE. Stop this run, then restart backend normally without the seed profile." : "PREVIEW ONLY. No documents written. Use --mybav.history.apply=true to write sample history.");
  }
}