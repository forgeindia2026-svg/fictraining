package com.fic.training.controller;

import com.fic.training.entity.Certificate;
import com.fic.training.repository.CertificateRepository;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/public/certificates")
public class PublicCertificateController {

    private final CertificateRepository certificateRepo;

    public PublicCertificateController(CertificateRepository certificateRepo) {
        this.certificateRepo = certificateRepo;
    }

    @GetMapping("/verify/{code}")
    public Map<String, Object> verify(@PathVariable String code) {
        Certificate cert = certificateRepo.findByCertificateCode(code.trim().toUpperCase())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Certificate not found"));
        return Map.of(
                "valid", true,
                "certificateCode", cert.getCertificateCode(),
                "candidateName", cert.getCandidate().getUser().getFullName(),
                "bankName", cert.getCandidate().getBank().getName(),
                "finalScore", cert.getFinalScore(),
                "issuedAt", cert.getIssuedAt()
        );
    }
}
