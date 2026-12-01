package com.mybav.be.controller;

import com.mybav.be.dto.ProfileResponse;
import com.mybav.be.dto.ProfileResponse.Settings;
import com.mybav.be.dto.ProfileResponse.Message;
import com.mybav.be.service.AuthService;
import com.mybav.be.service.ProfileService;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping(value = "/api/profile", produces = MediaType.APPLICATION_JSON_VALUE)
public class ProfileController {
    private static final Logger LOG = LoggerFactory.getLogger(ProfileController.class);
    private final AuthService auth;
    private final ProfileService service;
    public ProfileController(AuthService auth, ProfileService service) { this.auth = auth; this.service = service; }
    @GetMapping
    public ResponseEntity<ProfileResponse> get(@RequestHeader(value = "Authorization", required = false) String token) {
        return ok(service.get(auth.getCurrentUser(token)));
    }
    @PutMapping("/settings")
    public ResponseEntity<Settings> save(@RequestHeader(value = "Authorization", required = false) String token,
                                       @Valid @RequestBody Settings request) {
        return ok(service.saveSettings(auth.getCurrentUser(token), request));
    }
    private static <T> ResponseEntity<T> ok(T data) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(data);
    }
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Message> rejected(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore())
                .body(new Message(e.getStatusCode().value() == 401 ? "Vui lòng đăng nhập lại."
                        : "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau."));
    }
    @ExceptionHandler(org.springframework.web.bind.MethodArgumentNotValidException.class)
    public ResponseEntity<Message> invalid(Exception e) {
        return ResponseEntity.badRequest().body(new Message("Cài đặt không hợp lệ."));
    }
    @ExceptionHandler(Exception.class)
    public ResponseEntity<Message> error(Exception e) {
        LOG.error("Profile request failed", e);
        return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore())
                .body(new Message("Hiện tại hệ thống có lỗi. Vui lòng thử lại sau."));
    }
}
