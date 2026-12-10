package com.fic.training.controller;

import com.fic.training.entity.User;
import com.fic.training.repository.UserRepository;
import com.fic.training.security.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final UserRepository userRepo;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthController(
            UserRepository userRepo,
            PasswordEncoder passwordEncoder,
            JwtService jwtService) {
        this.userRepo = userRepo;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    public record LoginRequest(@NotBlank String loginId, @NotBlank String password) {}

    @PostMapping("/login")
    public ResponseEntity<Map<String, Object>> login(@Valid @RequestBody LoginRequest request) {
        String rawInput = request.loginId().trim();
        User user = resolveUserByLoginIdOrPhone(rawInput);
        if (user == null || !user.isActive() || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                    .body(Map.of("message", "Invalid Phone Number / Login ID or Password"));
        }
        String token = jwtService.generateToken(user.getLoginId(), user.getRole());
        return ResponseEntity.ok(Map.of(
                "accessToken", token,
                "loginId", user.getLoginId(),
                "fullName", user.getFullName(),
                "role", user.getRole().name()
        ));
    }

    private User resolveUserByLoginIdOrPhone(String rawInput) {
        // 1. Direct match by loginId (works for 10-digit phone Login IDs, FIC-*, and ADMIN-FIC-01)
        User direct = userRepo.findByLoginId(rawInput.toUpperCase()).orElse(null);
        if (direct != null) return direct;

        // 2. Normalized phone digit match (e.g. "+91 98401 22450" -> "9840122450")
        String digits = normalizePhoneDigits(rawInput);
        if (digits.length() >= 10) {
            User byDigitsId = userRepo.findByLoginId(digits).orElse(null);
            if (byDigitsId != null) return byDigitsId;

            for (User u : userRepo.findAll()) {
                if (u.getPhone() != null && digits.equals(normalizePhoneDigits(u.getPhone()))) {
                    return u;
                }
            }
        }
        return null;
    }

    private static String normalizePhoneDigits(String val) {
        if (val == null) return "";
        String onlyDigits = val.replaceAll("\\D", "");
        if (onlyDigits.length() == 12 && onlyDigits.startsWith("91")) {
            return onlyDigits.substring(2);
        }
        if (onlyDigits.length() == 11 && onlyDigits.startsWith("0")) {
            return onlyDigits.substring(1);
        }
        return onlyDigits;
    }
}
