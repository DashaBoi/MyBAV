package com.mybav.be.repository;

import com.google.api.core.ApiFuture;
import com.google.cloud.firestore.*;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;
import java.util.concurrent.*;
import org.springframework.stereotype.Repository;
import org.springframework.web.server.ResponseStatusException;

@Repository
public class AttendanceRepository {
    private final Firestore db;
    public AttendanceRepository(FirebaseApp app) { db = FirestoreClient.getFirestore(app); }
    public Firestore db() { return db; }
    public <T> T await(ApiFuture<T> future) {
        try { return future.get(25, TimeUnit.SECONDS); }
        catch (InterruptedException e) { Thread.currentThread().interrupt(); throw new IllegalStateException(e); }
        catch (ExecutionException e) {
            Throwable cause = e;
            while (cause != null) {
                if (cause instanceof ResponseStatusException status) throw status;
                cause = cause.getCause();
            }
            throw new IllegalStateException("Attendance storage operation failed", e);
        } catch (TimeoutException e) { throw new IllegalStateException("Attendance storage timeout", e); }
    }
}
