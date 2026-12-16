package com.mybav.be.controller;
import com.mybav.be.dto.AttendanceHistoryDto.*;
import com.mybav.be.service.*;
import jakarta.validation.Valid;
import java.util.List;
import org.slf4j.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
@RestController
@RequestMapping(value = "/api/attendance/history", produces = MediaType.APPLICATION_JSON_VALUE)
public class AttendanceHistoryController {
  private final AuthService auth;
  private final AttendanceHistoryService service;
  private static final Logger LOG = LoggerFactory.getLogger(AttendanceHistoryController.class);
  private static final String ERROR = "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";
  public AttendanceHistoryController(AuthService auth, AttendanceHistoryService service) {
    this.auth = auth;
    this.service = service;
  }
  private < T > ResponseEntity < T > ok(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
  @GetMapping("/sections") public ResponseEntity < List < Section >> sections(@RequestHeader(value = "Authorization", required = false) String token) {
    return ok(service.sections(auth.getCurrentUser(token)));
  }
  @GetMapping("/sections/{id}/lessons") public ResponseEntity < List < Lesson >> lessons(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.lessons(auth.getCurrentUser(token), id));
  }
  @GetMapping("/lessons/{id}/roster") public ResponseEntity < Roster > roster(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.roster(auth.getCurrentUser(token), id));
  }
  @PostMapping("/lessons/{id}/confirm") public ResponseEntity < Roster > confirm(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id, @Valid @RequestBody Confirm request) {
    return ok(service.confirm(auth.getCurrentUser(token), id, request));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Message > rejection(ResponseStatusException e) {
    int status = e.getStatusCode().value();
    return ResponseEntity.status(status).cacheControl(CacheControl.noStore()).body(new Message(
      status == 401 ? "Vui lòng đăng nhập lại." : isBusinessStatus(status) && e.getReason() != null ? e.getReason() : ERROR));
  }
  private boolean isBusinessStatus(int status) {
    return status == 400 || status == 409;
  }
  @ExceptionHandler(org.springframework.web.bind.MethodArgumentNotValidException.class)
  public ResponseEntity < Message > invalid(Exception e) {
    return ResponseEntity.badRequest().body(new Message("Thông tin điểm danh không hợp lệ."));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Message > error(Exception e) {
    LOG.error("Attendance history failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(new Message(ERROR));
  }
  public record Message(String message) {}
}