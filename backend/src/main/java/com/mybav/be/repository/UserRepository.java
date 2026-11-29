package com.mybav.be.repository;

import java.util.Optional;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

import com.google.cloud.firestore.DocumentSnapshot;
import com.google.cloud.firestore.Firestore;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;

import org.springframework.stereotype.Repository;

@Repository
public class UserRepository {

    private final Firestore database;

    public UserRepository(FirebaseApp app) {
        this.database = FirestoreClient.getFirestore(app);
    }

    public Optional<Map<String, Object>> findByUid(String uid)
            throws ExecutionException,
                   InterruptedException,
                   TimeoutException {

        DocumentSnapshot document = database.collection("users").document(uid)
                                            .get()
                                            .get(15, TimeUnit.SECONDS);

        if (!document.exists()) {
            return Optional.empty();
        }

        return Optional.of(document.getData());
    }
}