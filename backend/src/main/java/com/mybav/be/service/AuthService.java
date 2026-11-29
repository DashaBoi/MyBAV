package com.mybav.be.service;

import java.util.Map;
import java.util.Set;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeoutException;

import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;

import com.mybav.be.dto.UserResponse;
import com.mybav.be.repository.UserRepository;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService {

    private final FirebaseAuth auth;
    private final UserRepository userRepository;

    public AuthService(
            FirebaseApp app,
            UserRepository userRepository
    ) {
        this.auth = FirebaseAuth.getInstance(app);
        this.userRepository = userRepository;
    }

    public UserResponse getCurrentUser(String authorization) {
        String token = extractToken(authorization);
        String uid = verifyToken(token);

        Map<String, Object> profile;

        try {
            profile = userRepository.findByUid(uid)
                    .orElseThrow(() ->
                            new ResponseStatusException(
                                    HttpStatus.FORBIDDEN,
                                    "User profile has not been created"
                            )
                    );
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();

            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Profile lookup was interrupted"
            );
        } catch (ExecutionException | TimeoutException e) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Cannot load user profile"
            );
        }

        if (!Boolean.TRUE.equals(profile.get("isActive"))) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Account is inactive"
            );
        }

        String fullName = requiredText(profile, "fullName");
        String email = requiredText(profile, "email");
        String role = requiredText(profile, "role");

        if (!Set.of("student", "lecturer", "admin").contains(role)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Account role is invalid"
            );
        }

        return new UserResponse(uid, fullName, email, role);
    }

    private String extractToken(String authorization) {
        if (authorization == null) {
            throw unauthorized();
        }

        String[] parts = authorization.trim().split("\\s+", 2);

        if (parts.length != 2
                || !parts[0].equalsIgnoreCase("Bearer")
                || parts[1].isBlank()) {
            throw unauthorized();
        }

        return parts[1].trim();
    }

    private String verifyToken(String token) {
        try {
            FirebaseToken user = auth.verifyIdToken(token, true);
            return user.getUid();
        } catch (FirebaseAuthException e) {
            throw unauthorized();
        }
    }

    private String requiredText(
            Map<String, Object> profile,
            String field
    ) {
        Object value = profile.get(field);

        if (!(value instanceof String text) || text.isBlank()) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "User profile is incomplete"
            );
        }

        return text;
    }

    private ResponseStatusException unauthorized() {
        return new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "Firebase authentication failed"
        );
    }
}