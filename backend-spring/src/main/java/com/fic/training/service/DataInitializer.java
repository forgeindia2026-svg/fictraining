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

            if (!userRepo.existsByLoginId("FIC-HDFC-2026-01")) {
                workflowService.onboardCandidate(
                        "FIC-HDFC-2026-01",
                        "hdfc@123",
                        "Arun Kumar S",
                        "arun.kumar@fictraining.in",
                        "+91 98401 22450",
                        hdfc.getId());
            }
        };
    }
}
