package com.mybav.be.controller;
import com.mybav.be.dto.TeachingLeaveDto.*;
import com.mybav.be.service.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.*;
import org.springframework.web.server.ResponseStatusException;
import org.slf4j.*;
import java.util.Map;
@RestController
@RequestMapping(value = "/api/teaching-leave", produces = MediaType.APPLICATION_JSON_VALUE)
public class TeachingLeaveController {
  private static final Logger LOG = LoggerFactory.getLogger(TeachingLeaveController.class);
  private final AuthService auth;
  private final TeachingLeaveService service;
  public TeachingLeaveController(AuthService auth, TeachingLeaveService service) {
    this.auth = auth;
    this.service = service;
  }
  @GetMapping("/lessons/{id}") public ResponseEntity < Detail > detail(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.detail(auth.getCurrentUser(token), id));
  }
  @PostMapping("/lessons/{id}") public ResponseEntity < Detail > report(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id, @RequestBody Report body) {
    return ok(service.report(auth.getCurrentUser(token), id, body));
  }
  @GetMapping("/pending") public ResponseEntity < Page > pending(@RequestHeader(value = "Authorization", required = false) String token) {
    return ok(service.pending(auth.getCurrentUser(token)));
  }
  @PostMapping("/lessons/{id}/makeup") public ResponseEntity < Detail > schedule(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id, @RequestBody Schedule body) {
    return ok(service.schedule(auth.getCurrentUser(token), id, body));
  }
  private static < T > ResponseEntity < T > ok(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
  @ExceptionHandler(TeachingLeaveRules.Rejected.class) public ResponseEntity < Map < String, String >> rejected(TeachingLeaveRules.Rejected e) {
    return ResponseEntity.status(409).body(Map.of("code", e.code));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> denied(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).body(Map.of("code", "ACCESS_DENIED"));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> failed(Exception e) {
    LOG.error("Teaching leave request failed", e);
    return ResponseEntity.internalServerError().body(Map.of("code", "SYSTEM_ERROR"));
  }
}