package com.fic.training.service;

import com.fic.training.entity.Bank;
import com.fic.training.entity.TrainingModule;
import com.fic.training.entity.User;
import com.fic.training.model.Enums.UserRole;
import com.fic.training.repository.BankRepository;
import com.fic.training.repository.TrainingModuleRepository;
import com.fic.training.repository.UserRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.password.PasswordEncoder;

@Configuration
public class DataInitializer {

    @Bean
    CommandLineRunner seedDefaultAdminAndHdfcBank(
            UserRepository userRepo,
            BankRepository bankRepo,
            TrainingModuleRepository moduleRepo,
            CandidateWorkflowService workflowService,
            PasswordEncoder passwordEncoder) {
        return args -> {
            if (!userRepo.existsByLoginId("ADMIN-FIC-01")) {
                User admin = new User();
                admin.setLoginId("ADMIN-FIC-01");
                admin.setPasswordHash(passwordEncoder.encode("admin@123"));
                admin.setFullName("FIC Operations Admin");
                admin.setEmail("admin@fictraining.in");
                admin.setRole(UserRole.SUPER_ADMIN);
                userRepo.save(admin);
            }

            Bank hdfc = bankRepo.findByCodeIgnoreCase("HDFC").orElseGet(() -> {
                Bank bank = new Bank();
                bank.setName("HDFC Bank");
                bank.setCode("HDFC");
                bank.setRoleTitle("Retail Banking & Relationship Officer Track");
                bank.setDescription(
                        "End-to-end HDFC Bank recruitment preparation, assessment, grooming, and NISM readiness program.");
                return bankRepo.save(bank);
            });

            if (!userRepo.existsByLoginId("FIC-HDFC-2026-01")
                    && !userRepo.existsByLoginId("9840122450")) {
                workflowService.onboardCandidate(
                        "9840122450",
                        "hdfc@123",
                        "Arun Kumar S",
                        "arun.kumar@fictraining.in",
                        "9840122450",
                        hdfc.getId());
            }

            // Auto-migrate existing legacy CANDIDATE rows (e.g. FIC-HDFC-2026-01..05)
            // whose loginId is not yet a 10-digit mobile number to their stored phone number!
            java.util.Set<String> claimedLogins = new java.util.HashSet<>();
            for (User u : userRepo.findAll()) {
                if (u.getLoginId() != null) {
                    claimedLogins.add(u.getLoginId().trim().toUpperCase());
                }
            }
            for (User u : userRepo.findAll()) {
                if (u.getRole() != UserRole.CANDIDATE) continue;
                String currentLogin = u.getLoginId() == null ? "" : u.getLoginId().trim();
                if (currentLogin.matches("\\d{10}")) continue;

                String digits = normalizePhoneDigits(u.getPhone());
                // Skip placeholder default "+91 90000 00000" if unassigned
                if (digits.length() == 10
                        && !"9000000000".equals(digits)
                        && !claimedLogins.contains(digits)) {
                    claimedLogins.remove(currentLogin.toUpperCase());
                    claimedLogins.add(digits);
                    u.setLoginId(digits);
                    u.setPhone(digits);
                    userRepo.save(u);
                }
            }
        };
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
