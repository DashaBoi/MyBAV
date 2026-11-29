package com.mybav.be.controller;

import com.mybav.be.dto.UserResponse;
import com.mybav.be.service.AuthService;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class MeController {

    private final AuthService authService;

    public MeController(AuthService authService) {
        this.authService = authService;
    }

    @GetMapping(
            value = "/api/me",
            produces = "application/json"
    )
    public UserResponse me(
            @RequestHeader(
                    value = "Authorization",
                    required = false
            ) String authorization
    ) {
        return authService.getCurrentUser(authorization);
    }
}