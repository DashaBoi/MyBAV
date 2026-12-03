package com.mybav.be.service;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.DocumentSnapshot;
import com.google.cloud.firestore.FieldValue;
import com.google.cloud.firestore.Firestore;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import com.mybav.be.dto.ProfileResponse;
import com.mybav.be.dto.ProfileResponse.Settings;
import com.mybav.be.dto.UserResponse;
import org.springframework.stereotype.Service;
import java.util.HashMap;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

@Service
public class ProfileService {
    private final Firestore db;
    private final StudyResultsService results;
    public ProfileService(FirebaseApp app, StudyResultsService results) { db = FirestoreClient.getFirestore(app); this.results = results; }

    public ProfileResponse get(UserResponse user) {
        DocumentSnapshot account = await(db.collection("users").document(user.uid()).get());
        if (!account.exists()) throw new IllegalStateException("Missing account profile");
        boolean student = "student".equals(user.role());
        DocumentSnapshot detail = await(db.collection(student ? "student_profiles" : "staff_profiles")
                .document(user.uid()).get());
        String curriculumName = null, curriculumStatus = null;
        Integer requiredCredits = null;
        String curriculumId = text(detail, "curriculumId");
        if (student && curriculumId != null) {
            DocumentSnapshot curriculum = await(db.collection("curricula").document(curriculumId).get());
            curriculumName = DisplayLanguage.field(curriculum, "name", "nameEn");
            curriculumStatus = text(curriculum, "status");
            Object raw = curriculum.get("requiredCredits");
            if (raw instanceof Number n && n.doubleValue() == n.intValue() && n.intValue() > 0) {
                requiredCredits = n.intValue();
            }
        }
        Integer completedCredits = student ? results.get(user).summary().completedCredits() : null;
        return new ProfileResponse(user.uid(), user.fullName(), user.email(), user.role(),
                text(detail, "studentCode"), text(detail, "cohortClassCode"), text(detail, "programCode"),
                DisplayLanguage.field(detail, "department", "departmentEn"), DisplayLanguage.field(detail, "position", "positionEn"), curriculumName,
                curriculumStatus, requiredCredits, completedCredits, settings(account));
    }

    public Settings saveSettings(UserResponse user, Settings settings) {
        if (!Set.of("vi", "en").contains(settings.language())) throw new IllegalArgumentException("Invalid language");
        Map<String, Object> updates = new HashMap<>();
        updates.put("preferredLanguage", settings.language());
        updates.put("notificationPreferences", Map.of(
                "general", settings.generalNotifications(),
                "scheduleReminders", settings.scheduleReminders(),
                "classChanges", settings.classChanges()));
        updates.put("updatedAt", FieldValue.serverTimestamp());
        // update only the authenticated account; never overwrite other user fields.
        await(db.collection("users").document(user.uid()).update(updates));
        return settings;
    }

    private static Settings settings(DocumentSnapshot d) {
        String language = "en".equals(text(d, "preferredLanguage")) ? "en" : "vi";
        Object raw = d.get("notificationPreferences");
        Map<?, ?> values = raw instanceof Map<?, ?> m ? m : Map.of();
        return new Settings(language, flag(values, "general", true),
                flag(values, "scheduleReminders", false), flag(values, "classChanges", true));
    }
    private static boolean flag(Map<?, ?> m, String key, boolean fallback) {
        return m.get(key) instanceof Boolean b ? b : fallback;
    }
    private static String text(DocumentSnapshot d, String key) {
        if (!d.exists()) return null;
        Object value = d.get(key);
        return value instanceof String s && !s.isBlank() ? s : null;
    }
    private static <T> T await(ApiFuture<T> future) {
        try { return future.get(30, TimeUnit.SECONDS); }
        catch (InterruptedException e) { Thread.currentThread().interrupt(); throw new IllegalStateException(e); }
        catch (ExecutionException | TimeoutException e) { throw new IllegalStateException(e); }
    }
}
