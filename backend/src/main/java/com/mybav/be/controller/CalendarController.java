package com.mybav.be.controller;

import com.mybav.be.dto.CalendarResponse;
import com.mybav.be.service.AuthService;
import com.mybav.be.service.CalendarService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;

@RestController
@RequestMapping(value = "/api/calendar", produces = MediaType.APPLICATION_JSON_VALUE)
public class CalendarController {
    private static final Logger LOG = LoggerFactory.getLogger(CalendarController.class);
    private static final String MESSAGE = "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";
    private final AuthService auth;
    private final CalendarService calendar;
    public CalendarController(AuthService auth, CalendarService calendar) { this.auth = auth; this.calendar = calendar; }
    @GetMapping("/options")
    public ResponseEntity<CalendarResponse.Options> options(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(calendar.options(auth.getCurrentUser(authorization)));
    }
    @GetMapping("/week")
    public ResponseEntity<CalendarResponse.Week> week(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @RequestParam("startDate") String startDate,
            @RequestParam("termId") String termId,
            @RequestParam("round") int round) {
        var user = auth.getCurrentUser(authorization);
        LocalDate first;
        try { first = LocalDate.parse(startDate); }
        catch (DateTimeParseException e) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST); }
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(calendar.week(user, first, termId, round));
    }
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiError> status(ResponseStatusException e) {
        LOG.warn("Calendar request rejected: HTTP {}", e.getStatusCode().value());
        return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(new ApiError(MESSAGE));
    }
    @ExceptionHandler({MissingServletRequestParameterException.class, MethodArgumentTypeMismatchException.class})
    public ResponseEntity<ApiError> invalidParameter(Exception e) {
        LOG.warn("Invalid calendar query parameter");
        return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(new ApiError(MESSAGE));
    }
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiError> error(Exception e) {
        LOG.error("Calendar request failed", e);
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).cacheControl(CacheControl.noStore()).body(new ApiError(MESSAGE));
    }
    public record ApiError(String message) {}
}
