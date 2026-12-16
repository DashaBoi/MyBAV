package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.auth.*;
import com.mybav.be.service.RegistrationReferenceData;
import com.mybav.be.service.RegistrationReferenceData.Teacher;
import java.text.Normalizer;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Plans accounts for PDF lecturers. No emails or notifications are sent. */
public final class RegistrationLecturerAccounts {
  private RegistrationLecturerAccounts() {}
  public record Account(Teacher reference, String uid, String email, boolean createAuth, boolean reused) {}
  public record Document(DocumentReference ref, Map < String, Object > data) {}
  public record Plan(List < Account > accounts, List < Document > documents) {
    public String uid(String key) {
      return accounts.stream().filter(a -> a.reference().key().equals(key)).findFirst().orElseThrow().uid();
    }
    public boolean needsPassword() {
      return accounts.stream().anyMatch(Account::createAuth);
    }
    public void createMissing(FirebaseAuth auth, String password) throws FirebaseAuthException {
      for (var account: accounts)
        if (account.createAuth()) auth.createUser(new UserRecord.CreateRequest()
          .setUid(account.uid()).setEmail(account.email()).setDisplayName(account.reference().name()).setPassword(password).setDisabled(false));
    }
  }
  public static String normalizedName(String name) {
    return Normalizer.normalize(name, Normalizer.Form.NFD).replaceAll("\\p{M}", "").replace('đ', 'd').replace('Đ', 'D').toLowerCase(Locale.ROOT).replaceAll("\\s+", " ").trim();
  }
  private static String s(DocumentSnapshot doc, String field) {
    return doc.exists() && doc.get(field) instanceof String value ? value : "";
  }
  private static UserRecord find(FirebaseAuth auth, String value, boolean email) throws FirebaseAuthException {
    try {
      return email ? auth.getUserByEmail(value) : auth.getUser(value);
    } catch (FirebaseAuthException e) {
      if (e.getAuthErrorCode() == AuthErrorCode.USER_NOT_FOUND) return null;
      throw e;
    }
  }
  private static Map < String, Object > tagged(String uid, Map < String, Object > values) {
    var out = new HashMap < > (values);
    out.put("registrationDemo", true);
    out.put("demoOwnerUid", uid);
    out.put("registrationReferenceTeacher", true);
    out.put("createdAt", Timestamp.now());
    return out;
  }
  public static Plan plan(Firestore db, FirebaseAuth auth) throws Exception {
    var existing = db.collection("users").whereEqualTo("role", "lecturer").get().get(30, TimeUnit.SECONDS).getDocuments();
    var accounts = new ArrayList < Account > ();
    var documents = new ArrayList < Document > ();
    for (var reference: RegistrationReferenceData.TEACHERS) {
      var matches = existing.stream().filter(d -> normalizedName(s(d, "fullName")).equals(normalizedName(reference.name()))).toList();
      if (matches.size() > 1) throw new IllegalStateException("Multiple lecturer accounts named " + reference.name() + ". Resolve duplicate records first.");
      boolean reused = !matches.isEmpty();
      String uid = reused ? matches.getFirst().getId() : reference.uid();
      var userRef = db.collection("users").document(uid);
      var user = userRef.get().get(30, TimeUnit.SECONDS);
      if (user.exists() && (!"lecturer".equals(s(user, "role")) || !normalizedName(s(user, "fullName")).equals(normalizedName(reference.name())) || !Boolean.TRUE.equals(user.getBoolean("isActive"))))
        throw new IllegalStateException("Existing lecturer UID has another name, role or is inactive: " + reference.name());
      UserRecord authUser = find(auth, uid, false);
      String email = reused ? s(user, "email") : reference.email();
      if (email.isBlank() || !email.contains("@")) throw new IllegalStateException("Existing lecturer has no valid email: " + reference.name());
      var byEmail = find(auth, email, true);
      if (byEmail != null && !uid.equals(byEmail.getUid())) throw new IllegalStateException("Lecturer email belongs to another UID: " + email);
      if (authUser != null && (authUser.isDisabled() || !email.equalsIgnoreCase(Objects.toString(authUser.getEmail(), ""))))
        throw new IllegalStateException("Lecturer Auth record is disabled or has a different email: " + reference.name());
      if (!user.exists()) documents.add(new Document(userRef, tagged(uid, Map.of("fullName", reference.name(), "email", email, "role", "lecturer", "isActive", true,
        "preferredLanguage", "vi", "notificationPreferences", Map.of("general", true, "scheduleReminders", false, "classChanges", true)))));
      var staffRef = db.collection("staff_profiles").document(uid);
      var staff = staffRef.get().get(30, TimeUnit.SECONDS);
      if (!staff.exists()) documents.add(new Document(staffRef, tagged(uid, Map.of("position", "Giảng viên", "positionEn", "Lecturer", "department", "Học viện Ngân hàng", "departmentEn", "Banking Academy"))));
      accounts.add(new Account(reference, uid, email, authUser == null, reused));
      System.out.println("LECTURER | " + reference.name() + " | " + email + " | " + (authUser == null ? "NEW LOGIN" : "EXISTING LOGIN - password preserved"));
    }
    return new Plan(List.copyOf(accounts), List.copyOf(documents));
  }
}