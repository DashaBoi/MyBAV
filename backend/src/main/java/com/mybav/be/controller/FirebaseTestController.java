package com.mybav.be.controller;

import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

import com.google.cloud.firestore.DocumentSnapshot;
import com.google.firebase.FirebaseApp;
import com.google.firebase.cloud.FirestoreClient;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class FirebaseTestController {

    private final FirebaseApp firebaseApp;

    public FirebaseTestController(FirebaseApp firebaseApp) {
        this.firebaseApp = firebaseApp;
    }

    @GetMapping("/api/test/firestore")
    public ResponseEntity<Map<String, Object>> testFirestore()
            throws ExecutionException,
                   InterruptedException,
                   TimeoutException {

        DocumentSnapshot document =
                FirestoreClient.getFirestore(firebaseApp)
                        .collection("connection_tests")
                        .document("backend")
                        .get()
                        .get(15, TimeUnit.SECONDS);

        if (!document.exists()) {
            return ResponseEntity.status(404).body(
                    Map.<String, Object>of(
                            "status", "document_not_found",
                            "path", "connection_tests/backend"
                    )
            );
        }

        return ResponseEntity.ok(
                Map.<String, Object>of(
                        "status", "ok",
                        "documentId", document.getId(),
                        "data", document.getData()
                )
        );
    }
}