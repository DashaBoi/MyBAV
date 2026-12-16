package com.mybav.be.controller;

import com.mybav.be.dto.LecturerResponse.*;
import com.mybav.be.service.AuthService;
import com.mybav.be.service.LecturerService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.*;

@RestController
@RequestMapping(value = "/api/lecturers", produces = MediaType.APPLICATION_JSON_VALUE)
public class LecturerController {
  private static final Logger LOG = LoggerFactory.getLogger(LecturerController.class);
  private final AuthService auth;
  private final LecturerService service;
  public LecturerController(AuthService auth, LecturerService service) {
    this.auth = auth;
    this.service = service;
  }
  @GetMapping public ResponseEntity < List < Card >> list(@RequestHeader(value = "Authorization", required = false) String token) {
    return ok(service.list(auth.getCurrentUser(token)));
  }
  @GetMapping("/{uid}") public ResponseEntity < Detail > detail(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("uid") String uid) {
    return ok(service.detail(auth.getCurrentUser(token), uid));
  }
  private static < T > ResponseEntity < T > ok(T value) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(value);
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> rejected(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", e.getStatusCode().value() == 404 ? "NOT_FOUND" : "ACCESS_DENIED"));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> error(Exception e) {
    LOG.error("Lecturer directory request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(Map.of("code", "SYSTEM_ERROR"));
  }
}