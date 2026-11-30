package com.mybav.be.controller;

import com.mybav.be.dto.ScheduleResponse;
import com.mybav.be.dto.UserResponse;
import com.mybav.be.service.AuthService;
import com.mybav.be.service.ScheduleService;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;

import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;

@RestController
@RequestMapping("/api/schedule")
public class ScheduleController {

    private static final Logger log =
            LoggerFactory.getLogger(ScheduleController.class);

    private static final String ERROR_MESSAGE =
            "Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.";

    private final AuthService authService;
    private final ScheduleService scheduleService;

    public ScheduleController(
            AuthService authService,
            ScheduleService scheduleService
    ) {
        this.authService = authService;
        this.scheduleService = scheduleService;
    }

    @GetMapping(produces = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ScheduleResponse> getSchedule(
            @RequestHeader(
                    value = "Authorization",
                    required = false
            ) String authorization,

            @RequestParam(
                    value = "date",
                    required = false
            ) String date
    ) {
        // Dùng lại bước xác thực của /api/me.
        UserResponse user =
                authService.getCurrentUser(authorization);

        LocalDate selectedDate;

        try {
            selectedDate = date == null
                    ? LocalDate.now(
                            ZoneId.of("Asia/Ho_Chi_Minh")
                    )
                    : LocalDate.parse(date);

        } catch (DateTimeParseException e) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST
            );
        }

        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .body(
                        scheduleService.getSchedule(
                                user,
                                selectedDate
                        )
                );
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiError> handleStatus(
            ResponseStatusException e
    ) {
        log.warn(
                "Schedule request rejected: HTTP {}",
                e.getStatusCode().value()
        );

        return ResponseEntity
                .status(e.getStatusCode())
                .cacheControl(CacheControl.noStore())
                .body(new ApiError(ERROR_MESSAGE));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiError> handleError(
            Exception e
    ) {
        log.error("Cannot load schedule.", e);

        return ResponseEntity
                .status(HttpStatus.INTERNAL_SERVER_ERROR)
                .cacheControl(CacheControl.noStore())
                .body(new ApiError(ERROR_MESSAGE));
    }

    public record ApiError(String message) {}
}