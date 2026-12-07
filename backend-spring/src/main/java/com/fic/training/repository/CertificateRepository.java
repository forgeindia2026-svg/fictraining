package com.fic.training.repository;

import com.fic.training.entity.Certificate;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CertificateRepository extends JpaRepository<Certificate, UUID> {
    Optional<Certificate> findByCandidateId(UUID candidateId);
    Optional<Certificate> findByCertificateCode(String certificateCode);
}
