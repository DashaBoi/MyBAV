package com.mybav.be.repository;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import org.springframework.stereotype.Repository;
import java.util.*;
import java.util.concurrent.*;

@Repository
public class CalendarRepository {
    private final Firestore db;
    public CalendarRepository(FirebaseApp app) { db = FirestoreClient.getFirestore(app); }
    public List<QueryDocumentSnapshot> enrollments(String uid) {
        return await(db.collection("enrollments").whereEqualTo("studentId", uid).get()).getDocuments();
    }
    public List<QueryDocumentSnapshot> lecturerSections(String uid) {
        return await(db.collection("class_sections").whereEqualTo("lecturerId", uid).get()).getDocuments();
    }
    public List<QueryDocumentSnapshot> lecturerLessons(String uid) {
        return await(db.collection("lessons").whereEqualTo("lecturerId", uid).get()).getDocuments();
    }
    public List<QueryDocumentSnapshot> allSections() {
        return await(db.collection("class_sections").get()).getDocuments();
    }
    public List<QueryDocumentSnapshot> lessonsBetween(String first, String last) {
        return await(db.collection("lessons")
                .whereGreaterThanOrEqualTo("lessonDate", first)
                .whereLessThanOrEqualTo("lessonDate", last).get()).getDocuments();
    }
    public Map<String, DocumentSnapshot> many(String collection, Collection<String> ids) {
        Map<String, DocumentSnapshot> result = new LinkedHashMap<>();
        List<String> values = new ArrayList<>(new LinkedHashSet<>(ids));
        for (int offset = 0; offset < values.size(); offset += 100) {
            List<String> chunk = values.subList(offset, Math.min(offset + 100, values.size()));
            DocumentReference[] refs = chunk.stream()
                    .map(id -> db.collection(collection).document(id)).toArray(DocumentReference[]::new);
            for (DocumentSnapshot document : await(db.getAll(refs))) result.put(document.getId(), document);
        }
        return result;
    }
    private static <T> T await(ApiFuture<T> task) {
        try { return task.get(20, TimeUnit.SECONDS); }
        catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Calendar read interrupted", e);
        } catch (ExecutionException | TimeoutException e) {
            task.cancel(true);
            throw new IllegalStateException("Calendar read failed", e);
        }
    }
}
