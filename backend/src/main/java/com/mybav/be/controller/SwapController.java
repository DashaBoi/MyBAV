package com.mybav.be.controller;
import com.mybav.be.dto.SwapDto.*;
import com.mybav.be.service.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.*;
import org.springframework.web.server.ResponseStatusException;
import org.slf4j.*;
import java.util.Map;
@RestController
@RequestMapping(value = "/api/swaps", produces = MediaType.APPLICATION_JSON_VALUE)
public class SwapController {
  private static final Logger LOG = LoggerFactory.getLogger(SwapController.class);
  private final AuthService auth;
  private final SwapService service;
  public SwapController(AuthService auth, SwapService service) {
    this.auth = auth;
    this.service = service;
  }
  private static < T > ResponseEntity < T > ok(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
  @GetMapping public ResponseEntity < Page > page(@RequestHeader(value = "Authorization", required = false) String token) {
    return ok(service.page(auth.getCurrentUser(token)));
  }
  @PostMapping("/evaluate") public ResponseEntity < Evaluation > evaluate(@RequestHeader(value = "Authorization", required = false) String token, @RequestBody NewPost body) {
    return ok(service.evaluate(auth.getCurrentUser(token), body));
  }
  @PostMapping("/posts") public ResponseEntity < Result > post(@RequestHeader(value = "Authorization", required = false) String token, @RequestBody NewPost body) {
    return ok(service.post(auth.getCurrentUser(token), body));
  }
  @PostMapping("/posts/{id}/proposals") public ResponseEntity < Result > propose(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.propose(auth.getCurrentUser(token), id));
  }
  @PostMapping("/posts/{id}/cancel") public ResponseEntity < Result > cancel(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.cancel(auth.getCurrentUser(token), id));
  }
  @PostMapping("/proposals/{id}") public ResponseEntity < Result > decision(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id, @RequestBody Decision body) {
    return ok(service.decide(auth.getCurrentUser(token), id, body));
  }
  @ExceptionHandler(SwapRules.Rejected.class) public ResponseEntity < Map < String, String >> rejected(SwapRules.Rejected e) {
    return ResponseEntity.status(409).cacheControl(CacheControl.noStore()).body(Map.of("code", e.code));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> denied(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", e.getStatusCode().value() == 401 ? "SESSION_EXPIRED" : "ACCESS_DENIED"));
  }
  @ExceptionHandler({
    org.springframework.http.converter.HttpMessageNotReadableException.class,
    IllegalArgumentException.class
  }) public ResponseEntity < Map < String, String >> invalid(Exception e) {
    return ResponseEntity.badRequest().body(Map.of("code", "INVALID_REQUEST"));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> failed(Exception e) {
    LOG.error("Class swap request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(Map.of("code", "SYSTEM_ERROR"));
  }
}