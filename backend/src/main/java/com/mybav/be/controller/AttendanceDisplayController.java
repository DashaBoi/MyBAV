package com.mybav.be.controller;
import com.mybav.be.dto.AttendanceDisplayDto;
import com.mybav.be.service.AttendanceService;
import jakarta.validation.Valid;
import org.slf4j.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
@RestController
@RequestMapping(value = "/api/attendance/display", produces = MediaType.APPLICATION_JSON_VALUE)
public class AttendanceDisplayController {
  private static final Logger LOG = LoggerFactory.getLogger(AttendanceDisplayController.class);
  private static final String ERROR = "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";
  private final AttendanceService service;
  public AttendanceDisplayController(AttendanceService service) {
    this.service = service;
  }
  @PostMapping
  public ResponseEntity < AttendanceDisplayDto.Display > display(@Valid @RequestBody AttendanceDisplayDto.Request request) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(service.presentation(request));
  }
  @ExceptionHandler(ResponseStatusException.class)
  public ResponseEntity < Message > rejected(ResponseStatusException e) {
    return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(new Message(
      e.getStatusCode().value() == 409 || e.getStatusCode().value() == 404 ? e.getReason() : "Liên kết điểm danh không hợp lệ."));
  }
  @ExceptionHandler(org.springframework.web.bind.MethodArgumentNotValidException.class)
  public ResponseEntity < Message > invalid(Exception e) {
    return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(new Message("Liên kết điểm danh không hợp lệ."));
  }
  @ExceptionHandler(Exception.class)
  public ResponseEntity < Message > error(Exception e) {
    LOG.error("Attendance display failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(new Message(ERROR));
  }
  public record Message(String message) {}
}