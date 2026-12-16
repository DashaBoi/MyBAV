package com.mybav.be.config;

import com.google.cloud.Timestamp;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.*;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Explicit runner for one dedicated test administrator. Never prints or stores the password. */
@Component
@Profile("seed-admin-account")
public class MyBavAdminAccountSeed implements CommandLineRunner {
  private static final String PROJECT = "mybav-7d5fb";
  private static final String UID = "mybav-admin-hoai-thu";
  private static final String EMAIL = "hoaithu.admin@mybav.example";
  private static final String NAME = "Phùng Thị Hoài Thu";
  private final FirebaseApp app;
  private final boolean apply;
  private final String password;
  public MyBavAdminAccountSeed(FirebaseApp app, @Value("${mybav.admin.apply:false}") boolean apply, @Value("${MYBAV_ADMIN_PASSWORD:}") String password) {
    this.app = app;
    this.apply = apply;
    this.password = password;
  }
  @Override public void run(String...args) throws Exception {
    var db = FirestoreClient.getFirestore(app);
    if (!PROJECT.equals(db.getOptions().getProjectId())) throw new IllegalStateException("Expected Firebase project " + PROJECT);
    if (!apply) {
      System.out.println("ADMIN PREVIEW: " + NAME + " / " + EMAIL + " / uid " + UID + ". No writes. Add --mybav.admin.apply=true to create this account.");
      return;
    }
    var auth = FirebaseAuth.getInstance(app);
    UserRecord existing = find(auth, UID, false), byEmail = find(auth, EMAIL, true);
    if (byEmail != null && !UID.equals(byEmail.getUid())) throw new IllegalStateException("This email belongs to a different UID. No account was changed.");
    if (existing != null && !EMAIL.equalsIgnoreCase(Objects.toString(existing.getEmail(), ""))) throw new IllegalStateException("Dedicated UID belongs to a different email. No account was changed.");
    var userRef = db.collection("users").document(UID);
    var before = userRef.get().get(30, TimeUnit.SECONDS);
    if (before.exists() && !"admin".equals(before.getString("role"))) throw new IllegalStateException("Existing users document is not an admin. No account was changed.");
    if (existing != null && existing.isDisabled()) throw new IllegalStateException("Dedicated account is disabled. Check Authentication before rerunning.");
    boolean created = false;
    if (existing == null) {
      if (password.length() < 8 || !password.matches(".*[A-Za-z].*") || !password.matches(".*[0-9].*")) throw new IllegalStateException("Set MYBAV_ADMIN_PASSWORD to at least 8 characters with letters and digits.");
      auth.createUser(new UserRecord.CreateRequest().setUid(UID).setEmail(EMAIL).setDisplayName(NAME).setPassword(password).setDisabled(false).setEmailVerified(false));
      created = true;
    }

    db.runTransaction(tx -> {
      var user = tx.get(userRef).get();
      if (user.exists() && !"admin".equals(user.getString("role"))) throw new IllegalStateException("Role conflict. Firestore documents were not changed.");
      var staffRef = db.collection("staff_profiles").document(UID);
      var staff = tx.get(staffRef).get();
      Timestamp now = Timestamp.now();Map < String,
      Object > account = new HashMap < > ();
      account.put("fullName", NAME);account.put("email", EMAIL);account.put("role", "admin");account.put("isActive", true);account.put("updatedAt", now);
      if (!user.exists()) {
        account.put("createdAt", now);
        account.put("preferredLanguage", "vi");
        account.put("notificationPreferences", Map.of("general", true, "scheduleReminders", false, "classChanges", true));
      }
      Map < String,
      Object > profile = new HashMap < > ();profile.put("position", "Quản trị viên");profile.put("updatedAt", now);
      if (!staff.exists()) {
        profile.put("department", "Quản trị hệ thống");
        profile.put("createdAt", now);
      }
      tx.set(userRef, account, SetOptions.merge());tx.set(staffRef, profile, SetOptions.merge());
      return null;
    }).get(40, TimeUnit.SECONDS);
    System.out.println("ADMIN READY: " + NAME + " | " + EMAIL + " | UID: " + UID);
    System.out.println(created ? "Sign in with the password you entered. No email was sent." : "Existing password was preserved. No email was sent.");
    System.out.println("Stop and restart backend normally without seed-admin-account profile.");
  }
  private static UserRecord find(FirebaseAuth auth, String value, boolean email) throws FirebaseAuthException {
    try {
      return email ? auth.getUserByEmail(value) : auth.getUser(value);
    } catch (FirebaseAuthException e) {
      if (e.getAuthErrorCode() == AuthErrorCode.USER_NOT_FOUND) return null;
      throw e;
    }
  }
}