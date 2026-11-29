package com.mybav.be.controller;

import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {

    @GetMapping("/api/health")
    public Map<String, String> health() {
        return Map.of("status", "ok","application", "MyBAV");
    }

    @GetMapping("/api/test/route")
    public Map<String, String> testRoute() {
        return Map.of("status", "route-ok");
    }    
}