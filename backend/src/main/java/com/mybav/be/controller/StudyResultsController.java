package com.mybav.be.controller;

import com.mybav.be.dto.StudyResultsResponse;
import com.mybav.be.service.AuthService;
import com.mybav.be.service.StudyResultsService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.Map;

@RestController
@RequestMapping(value = "/api/study-results", produces = MediaType.APPLICATION_JSON_VALUE)
public class StudyResultsController {
  private static final Logger LOG = LoggerFactory.getLogger(StudyResultsController.class);
  private final AuthService auth;
  private final StudyResultsService service;
  public StudyResultsController(AuthService auth, StudyResultsService service) {
    this.auth = auth;
    this.service = service;
  }
  @GetMapping public ResponseEntity < StudyResultsResponse > get(@RequestHeader(value = "Authorization", required = false) String token) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(service.get(auth.getCurrentUser(token)));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> rejected(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", "ACCESS_DENIED"));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> error(Exception e) {
    LOG.error("Study results request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(Map.of("code", "SYSTEM_ERROR"));
  }
}