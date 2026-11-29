package com.mybav.be.controller;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;

import com.google.cloud.firestore.DocumentSnapshot;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;
import com.google.firebase.cloud.FirestoreClient;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class MeController {

    private final FirebaseApp firebaseApp;

    public MeController(FirebaseApp firebaseApp) {
        this.firebaseApp = firebaseApp;
    }

    @GetMapping(value = "/api/me", produces = "application/json")
    public Map<String, Object> me(
            @RequestHeader(
                value = "Authorization",
                required = false
            ) String authorization
    ) throws Exception {

        if (authorization == null
                || !authorization.startsWith("Bearer ")
                || authorization.substring(7).isBlank()) {
            throw new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "Missing Firebase ID token"
            );
        }

        String idToken = authorization.substring(7).trim();
        FirebaseToken decodedToken;

        try {
            decodedToken = FirebaseAuth.getInstance(firebaseApp)
                    .verifyIdToken(idToken, true);
        } catch (FirebaseAuthException e) {
            throw new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "Firebase authentication failed"
            );
        }

        String uid = decodedToken.getUid();

        DocumentSnapshot user =
                FirestoreClient.getFirestore(firebaseApp)
                        .collection("users")
                        .document(uid)
                        .get()
                        .get(15, TimeUnit.SECONDS);

        if (!user.exists()) {
            throw new ResponseStatusException(
                HttpStatus.FORBIDDEN,
                "User profile has not been created"
            );
        }

        if (!Boolean.TRUE.equals(user.getBoolean("isActive"))) {
            throw new ResponseStatusException(
                HttpStatus.FORBIDDEN,
                "Account is inactive"
            );
        }

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("uid", uid);
        result.put("fullName", user.getString("fullName"));
        result.put("email", user.getString("email"));
        result.put("role", user.getString("role"));

        return result;
    }
}