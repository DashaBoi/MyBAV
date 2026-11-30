package com.mybav.be.controller;

import com.mybav.be.dto.AttendanceDto.*;
import com.mybav.be.dto.AttendanceDto;
import com.mybav.be.service.*;
import jakarta.validation.Valid;
import org.slf4j.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping(value="/api/attendance", produces=MediaType.APPLICATION_JSON_VALUE)
public class AttendanceController {
    private static final Logger LOG=LoggerFactory.getLogger(AttendanceController.class);
    private static final String MESSAGE="Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";
    private final AuthService auth;
    private final AttendanceService attendance;
    public AttendanceController(AuthService auth,AttendanceService attendance) {
        this.auth=auth; this.attendance=attendance;
    }
    private <T> ResponseEntity<T> ok(T body) { return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body); }
    @GetMapping("/today")
    public ResponseEntity<Today> today(@RequestHeader(value="Authorization",required=false) String authorization) {
        return ok(attendance.today(auth.getCurrentUser(authorization)));
    }
    @GetMapping("/lessons/{lessonId}/session")
    public ResponseEntity<Session> session(@RequestHeader(value="Authorization",required=false) String authorization,
            @PathVariable("lessonId") String lessonId) {
        return ok(attendance.view(auth.getCurrentUser(authorization),lessonId));
    }
    @PostMapping("/lessons/{lessonId}/open")
    public ResponseEntity<Session> open(@RequestHeader(value="Authorization",required=false) String authorization,
            @PathVariable("lessonId") String lessonId) {
        return ok(attendance.open(auth.getCurrentUser(authorization),lessonId));
    }
    @PostMapping("/lessons/{lessonId}/close")
    public ResponseEntity<Session> close(@RequestHeader(value="Authorization",required=false) String authorization,
            @PathVariable("lessonId") String lessonId) {
        return ok(attendance.close(auth.getCurrentUser(authorization),lessonId));
    }
    @PostMapping("/check-in")
    public ResponseEntity<Result> checkIn(@RequestHeader(value="Authorization",required=false) String authorization,
            @Valid @RequestBody CheckIn request) {
        return ok(attendance.checkIn(auth.getCurrentUser(authorization),request));
    }
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<AttendanceDto.Error> rejected(ResponseStatusException e) {
        // Only explicitly written attendance business messages may be shown. Auth/internal reasons stay hidden.
        String message=e.getStatusCode().value()==401?"Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại."
            : (e.getStatusCode().value()==400 || e.getStatusCode().value()==409 || e.getStatusCode().value()==429)
                && e.getReason()!=null ? e.getReason() : MESSAGE;
        return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(new AttendanceDto.Error(message));
    }
    @ExceptionHandler(org.springframework.web.bind.MethodArgumentNotValidException.class)
    public ResponseEntity<AttendanceDto.Error> invalid(Exception e) {
        return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(new AttendanceDto.Error("Thông tin điểm danh không hợp lệ."));
    }
    @ExceptionHandler(Exception.class)
    public ResponseEntity<AttendanceDto.Error> error(Exception e) {
        LOG.error("Attendance request failed",e);
        return ResponseEntity.internalServerError().cacheControl(CacheControl.noStore()).body(new AttendanceDto.Error(MESSAGE));
    }
}
