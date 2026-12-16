package com.mybav.be.controller;
import com.mybav.be.dto.NotificationDto.*;
import com.mybav.be.service.*;
import jakarta.validation.Valid;
import org.slf4j.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
@RestController
@RequestMapping(value = "/api/notifications", produces = MediaType.APPLICATION_JSON_VALUE)
public class NotificationController {
  private static final Logger LOG = LoggerFactory.getLogger(NotificationController.class);
  private static final String ERROR = "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";
  private final AuthService auth;
  private final NotificationService service;
  public NotificationController(AuthService auth, NotificationService service) {
    this.auth = auth;
    this.service = service;
  }
  private < T > ResponseEntity < T > ok(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
  @GetMapping public ResponseEntity < Page > list(@RequestHeader(value = "Authorization", required = false) String token,
    @RequestParam(value = "category", defaultValue = "all") String category, @RequestParam(value = "unread", defaultValue = "false") boolean unread,
    @RequestParam(value = "cursor", required = false) String cursor) {
    return ok(service.list(auth.getCurrentUser(token), category, unread, cursor));
  }
  @GetMapping("/summary") public ResponseEntity < Summary > summary(@RequestHeader(value = "Authorization", required = false) String token) {
    return ok(service.summary(auth.getCurrentUser(token)));
  }
  @GetMapping("/{id}") public ResponseEntity < Detail > detail(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    return ok(service.detail(auth.getCurrentUser(token), id));
  }
  @PostMapping("/{id}/read") public ResponseEntity < Message > read(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable("id") String id) {
    service.read(auth.getCurrentUser(token), id);
    return ok(new Message("ok"));
  }
  @PostMapping("/read-all") public ResponseEntity < ReadBatch > readAll(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(value = "before", required = false) String before) {
    return ok(service.readAll(auth.getCurrentUser(token), before));
  }
  @PostMapping public ResponseEntity < Published > publish(@RequestHeader(value = "Authorization", required = false) String token, @Valid @RequestBody Publish request) {
    return ok(service.publish(auth.getCurrentUser(token), request));
  }
  @ExceptionHandler(ResponseStatusException.class) public ResponseEntity < Message > rejected(ResponseStatusException e) {
    int code = e.getStatusCode().value();
    return ResponseEntity.status(code).cacheControl(CacheControl.noStore()).body(new Message(
      code == 401 ? "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại." : (code == 400 || code == 404) && e.getReason() != null ? e.getReason() : ERROR));
  }
  @ExceptionHandler({
    org.springframework.web.bind.MethodArgumentNotValidException.class,
    org.springframework.web.method.annotation.MethodArgumentTypeMismatchException.class
  })
  public ResponseEntity < Message > invalid(Exception e) {
    return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(new Message("Thông tin thông báo không hợp lệ."));
  }
  @ExceptionHandler(Exception.class) public ResponseEntity < Message > error(Exception e) {
    LOG.error("Notification request failed", e);
    return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(new Message(ERROR));
  }
}