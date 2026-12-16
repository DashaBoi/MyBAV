package com.mybav.be.config;
import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.google.protobuf.Struct;
import com.google.protobuf.util.JsonFormat;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import java.nio.file.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.TimeUnit;
@Component
@Profile("registration-config")
public class RegistrationPolicyImport implements CommandLineRunner {
  private final Firestore db;
  private final String path;
  private final boolean apply;
  public RegistrationPolicyImport(FirebaseApp app, @Value("${MYBAV_REGISTRATION_CONFIG:}") String path, @Value("${MYBAV_REGISTRATION_APPLY:false}") boolean apply) {
    this.db = FirestoreClient.getFirestore(app);
    this.path = path;
    this.apply = apply;
  }
  @Override public void run(String...args) throws Exception {
    if (!"mybav-7d5fb".equals(db.getOptions().getProjectId())) throw new IllegalStateException("Wrong Firebase project");
    if (path.isBlank()) throw new IllegalStateException("Set MYBAV_REGISTRATION_CONFIG to your JSON file path");
    Struct.Builder json = Struct.newBuilder();
    JsonFormat.parser().merge(Files.readString(Path.of(path)), json);
    String termId = json.getFieldsOrThrow("termId").getStringValue();
    if (termId.isBlank() || termId.contains("/")) throw new IllegalStateException("Invalid termId");
    Map < String, Object > policy = new LinkedHashMap < > ();
    var fields = json.getFieldsOrThrow("registration").getStructValue().getFieldsMap();
    Set < String > allowed = Set.of("enabled", "minCredits", "maxCredits", "allowPassedRetake", "trialOpensAt", "trialClosesAt", "feedbackOpensAt", "feedbackClosesAt", "supplementalOpensAt", "supplementalClosesAt");
    for (var entry: fields.entrySet()) {
      String key = entry.getKey();
      var v = entry.getValue();
      if (!allowed.contains(key)) throw new IllegalStateException("Unknown registration field: " + key);
      if (key.endsWith("At")) {
        var time = Instant.parse(v.getStringValue());
        policy.put(key, Timestamp.ofTimeSecondsAndNanos(time.getEpochSecond(), time.getNano()));
      } else if (key.equals("minCredits") || key.equals("maxCredits")) {
        double n = v.getNumberValue();
        if (n != Math.rint(n)) throw new IllegalStateException("Credits must be integers");
        policy.put(key, (int) n);
      } else policy.put(key, v.getBoolValue());
    }
    if (!(policy.get("enabled") instanceof Boolean)) throw new IllegalStateException("enabled must be explicitly true or false");
    var ref = db.collection("academic_terms").document(termId);
    var term = ref.get().get(30, TimeUnit.SECONDS);
    if (!term.exists()) throw new IllegalStateException("Academic term does not exist: " + termId);
    // Validate with the same rules without writing anything to the real document.
    var trial = new com.mybav.be.service.RegistrationRules.Policy(true, (Integer) policy.get("minCredits"), (Integer) policy.get("maxCredits"),
      window(policy, "trial"), window(policy, "feedback"), window(policy, "supplemental"), Boolean.TRUE.equals(policy.get("allowPassedRetake")));
    if (!trial.valid()) throw new IllegalStateException("Invalid times or credit limits; require trial -> feedback -> supplemental, with no overlaps");
    System.out.println("Registration policy: project=mybav-7d5fb; term=" + termId + "; enabled=" + policy.get("enabled") + "; apply=" + apply);
    System.out.println("Only academic_terms/" + termId + ".registration will change; class status, students, enrollments, dates, attendance and results remain intact.");
    if (!apply) {
      System.out.println("PREVIEW ONLY. Set MYBAV_REGISTRATION_APPLY=true to apply.");
      return;
    }
    ref.update(Map.of("registration", policy, "updatedAt", FieldValue.serverTimestamp()), Precondition.updatedAt(term.getUpdateTime())).get(30, TimeUnit.SECONDS);
    System.out.println("DONE. Stop and restart backend normally without registration-config.");
  }
  private static com.mybav.be.service.RegistrationRules.Window window(Map < String, Object > p, String name) {
    return new com.mybav.be.service.RegistrationRules.Window(time(p.get(name + "OpensAt")), time(p.get(name + "ClosesAt")));
  }
  private static Instant time(Object v) {
    return v instanceof Timestamp t ? t.toDate().toInstant() : null;
  }
}