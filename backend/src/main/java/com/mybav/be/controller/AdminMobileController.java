package com.mybav.be.controller;
import com.mybav.be.dto.AdminMobileDto.*;
import com.mybav.be.dto.CalendarResponse;
import com.mybav.be.dto.NotificationDto;
import com.mybav.be.service.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.*;
import org.springframework.web.server.ResponseStatusException;
import org.slf4j.*;
import java.util.*;
@RestController
@RequestMapping(value = "/api/admin/mobile", produces = MediaType.APPLICATION_JSON_VALUE)
public class AdminMobileController {
  private static final Logger LOG = LoggerFactory.getLogger(AdminMobileController.class);
  private final AuthService auth;
  private final AdminMobileService service;
  private final NotificationService notifications;
  public AdminMobileController(AuthService auth, AdminMobileService service, NotificationService notifications) {
    this.auth = auth;
    this.service = service;
    this.notifications = notifications;
  }
  private static < T > ResponseEntity < T > ok(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
  @GetMapping("/catalog") public ResponseEntity < Catalog > catalog(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(value = "termId", required = false) String term) {
    return ok(service.catalog(auth.getCurrentUser(token), term));
  }
  @GetMapping("/sections/{id}/students") public ResponseEntity < Roster > students(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.roster(auth.getCurrentUser(token), id));
  }
  @GetMapping("/week") public ResponseEntity < CalendarResponse.Week > week(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam("startDate") String date, @RequestParam("termId") String term, @RequestParam(value = "sectionId", required = false) String section, @RequestParam(value = "lecturerId", required = false) String lecturer) {
    return ok(service.week(auth.getCurrentUser(token), date, term, section, lecturer));
  }
  @PostMapping("/notices") public ResponseEntity < NotificationDto.Published > notice(@RequestHeader(value = "Authorization", required = false) String token, @RequestBody Notice body) {
    var user = auth.getCurrentUser(token);
    AdminMobileService.admin(user);
    if (body == null) throw new IllegalArgumentException("INVALID_NOTICE");
    String title = AdminMobileRules.text(body.title(), 180), text = AdminMobileRules.text(body.body(), 4000);
    if (body.audience() == null || !Set.of("all", "student", "lecturer", "section").contains(body.audience())) throw new IllegalArgumentException("INVALID_NOTICE");
    if ("section".equals(body.audience()) && (body.sectionId() == null || body.sectionId().isBlank())) throw new IllegalArgumentException("INVALID_NOTICE");
    return ok(notifications.publish(user, new NotificationDto.Publish(title, text.substring(0, Math.min(180, text.length())), "<p>" + AdminMobileRules.escape(text).replace("\n", "<br>") + "</p>", List.of(), "general", body.audience(), body.sectionId(), null, null)));
  }
  @ExceptionHandler(IllegalArgumentException.class) public ResponseEntity < Map < String, String >> invalid(IllegalArgumentException e) {
    return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(Map.of("code", "INVALID_REQUEST"));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Map < String, String >> denied(ResponseStatusException e) {
    String code =
      switch (e.getStatusCode().value()) {
      case 401 -> "SESSION_EXPIRED";
      case 403 -> "ACCESS_DENIED";
      case 404 -> "NOT_FOUND";
      case 413 -> "RESULT_TOO_LARGE";
      case 400 -> "INVALID_REQUEST";
      default -> "SYSTEM_ERROR";
      };
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", code));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Map < String, String >> failed(Exception e) {
    LOG.error("Admin mobile request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(Map.of("code", "SYSTEM_ERROR"));
  }
}