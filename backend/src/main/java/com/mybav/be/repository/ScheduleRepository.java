package com.mybav.be.repository;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.DocumentReference;
import com.google.cloud.firestore.DocumentSnapshot;
import com.google.cloud.firestore.Firestore;
import com.google.cloud.firestore.QueryDocumentSnapshot;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;

import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

@Repository
public class ScheduleRepository {

    private final Firestore db;

    public ScheduleRepository(FirebaseApp app) {
        this.db = FirestoreClient.getFirestore(app);
    }

    public List<QueryDocumentSnapshot> findEnrollments(
            String studentId
    ) {
        return await(
                db.collection("enrollments")
                        .whereEqualTo("studentId", studentId)
                        .get()
        ).getDocuments();
    }

    public List<QueryDocumentSnapshot> findLessonsByDate(
            String date
    ) {
        return await(
                db.collection("lessons")
                        .whereEqualTo("lessonDate", date)
                        .get()
        ).getDocuments();
    }

    public Map<String, DocumentSnapshot> findByIds(
            String collection,
            Collection<String> ids
    ) {
        if (ids.isEmpty()) {
            return Map.of();
        }

        DocumentReference[] refs = ids.stream()
                .map(id -> db.collection(collection).document(id))
                .toArray(DocumentReference[]::new);

        List<DocumentSnapshot> snapshots =
                await(db.getAll(refs));

        Map<String, DocumentSnapshot> result = new HashMap<>();

        for (DocumentSnapshot snapshot : snapshots) {
            result.put(snapshot.getId(), snapshot);
        }

        return result;
    }

    private static <T> T await(ApiFuture<T> future) {
        try {
            return future.get(20, TimeUnit.SECONDS);

        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();

            throw new IllegalStateException(
                    "Firestore read interrupted.",
                    e
            );

        } catch (ExecutionException | TimeoutException e) {
            future.cancel(true);

            throw new IllegalStateException(
                    "Cannot read schedule from Firestore.",
                    e
            );
        }
    }
}