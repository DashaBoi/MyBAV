package com.mybav.be.controller;
import com.mybav.be.dto.RegistrationResponse.*;
import com.mybav.be.service.*;
import org.slf4j.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.Map;
@RestController
@RequestMapping(value = "/api/registration", produces = MediaType.APPLICATION_JSON_VALUE)
public class RegistrationController {
  private static final Logger LOG = LoggerFactory.getLogger(RegistrationController.class);
  private final AuthService auth;
  private final RegistrationService service;
  public RegistrationController(AuthService auth, RegistrationService service) {
    this.auth = auth;
    this.service = service;
  }
  @GetMapping public ResponseEntity < Page > page(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(value = "termId", required = false) String term) {
    return ok(service.page(auth.getCurrentUser(token), term));
  }
  @PostMapping public ResponseEntity < Result > command(@RequestHeader(value = "Authorization", required = false) String token, @RequestBody Command body) {
    return ok(service.command(auth.getCurrentUser(token), body));
  }
  private static < T > ResponseEntity < T > ok(T value) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(value);
  }
  @ExceptionHandler(RegistrationService.Rejected.class) public ResponseEntity < Map < String, String >> rejected(RegistrationService.Rejected e) {
    return ResponseEntity.status(409).cacheControl(CacheControl.noStore()).body(Map.of("code", e.code));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> denied(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", "ACCESS_DENIED"));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> error(Exception e) {
    LOG.error("Registration request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(Map.of("code", "SYSTEM_ERROR"));
  }
}