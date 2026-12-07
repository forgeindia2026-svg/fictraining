package com.fic.training.repository;

import com.fic.training.entity.Bank;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BankRepository extends JpaRepository<Bank, UUID> {
    Optional<Bank> findByCodeIgnoreCase(String code);
}
