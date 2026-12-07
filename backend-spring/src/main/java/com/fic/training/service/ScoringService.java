package com.fic.training.service;

import com.fic.training.entity.*;
import com.fic.training.model.Enums.ReadinessStatus;
import com.fic.training.model.Enums.ReviewStatus;
import com.fic.training.model.Enums.TrainingStage;
import com.fic.training.repository.*;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.Year;
import java.util.Comparator;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ScoringService {

    private final CandidateProfileRepository candidateRepo;
    private final AssessmentAttemptRepository attemptRepo;
    private final MockInterviewRepository mockRepo;
    private final GroomingSubmissionRepository groomingRepo;
    private final NismSubmissionRepository nismRepo;
    private final CertificateRepository certificateRepo;
    private final double overallReadyThreshold;

    public ScoringService(
            CandidateProfileRepository candidateRepo,
            AssessmentAttemptRepository attemptRepo,
            MockInterviewRepository mockRepo,
            GroomingSubmissionRepository groomingRepo,
            NismSubmissionRepository nismRepo,
            CertificateRepository certificateRepo,
            @Value("${fic.scoring.overall-ready-threshold:70.0}") double overallReadyThreshold) {
        this.candidateRepo = candidateRepo;
        this.attemptRepo = attemptRepo;
        this.mockRepo = mockRepo;
        this.groomingRepo = groomingRepo;
        this.nismRepo = nismRepo;
        this.certificateRepo = certificateRepo;
        this.overallReadyThreshold = overallReadyThreshold;
    }

    /**
     * Weighted formula:
     * Overall = 25% Assessment + 30% Mock Interview + 20% Grooming + 25% NISM
     */
    @Transactional
    public Optional<Certificate> evaluateAndPromoteIfReady(CandidateProfile candidate) {
        UUID cid = candidate.getId();

        Optional<BigDecimal> bestAssessment = attemptRepo.findByCandidateIdOrderByAttemptNumberAsc(cid)
                .stream()
                .filter(AssessmentAttempt::isPassed)
                .map(AssessmentAttempt::getScorePercent)
                .max(Comparator.naturalOrder());

        Optional<BigDecimal> bestMock = mockRepo.findByCandidateIdOrderByCompletedAtDesc(cid)
                .stream()
                .filter(MockInterview::isPassed)
                .map(MockInterview::getOverallScore)
                .max(Comparator.naturalOrder());

        Optional<BigDecimal> approvedGrooming = groomingRepo.findByCandidateIdOrderBySubmittedAtDesc(cid)
                .stream()
                .filter(g -> g.getReviewStatus() == ReviewStatus.APPROVED && g.getScore() != null)
                .map(GroomingSubmission::getScore)
                .findFirst();

        Optional<BigDecimal> verifiedNism = nismRepo.findByCandidateIdOrderBySubmittedAtDesc(cid)
                .stream()
                .filter(n -> n.getVerificationStatus() == ReviewStatus.APPROVED && n.getVerifiedScore() != null)
                .map(NismSubmission::getVerifiedScore)
                .findFirst();

        if (bestAssessment.isEmpty() || bestMock.isEmpty() || approvedGrooming.isEmpty() || verifiedNism.isEmpty()) {
            return Optional.empty();
        }

        BigDecimal overall = bestAssessment.get().multiply(BigDecimal.valueOf(0.25))
                .add(bestMock.get().multiply(BigDecimal.valueOf(0.30)))
                .add(approvedGrooming.get().multiply(BigDecimal.valueOf(0.20)))
                .add(verifiedNism.get().multiply(BigDecimal.valueOf(0.25)))
                .setScale(2, RoundingMode.HALF_UP);

        candidate.setOverallScore(overall);

        if (overall.doubleValue() >= overallReadyThreshold) {
            candidate.setReadinessStatus(ReadinessStatus.INTERVIEW_READY);
            candidate.setCurrentStage(TrainingStage.COMPLETED);
            if (candidate.getInterviewReadyAt() == null) {
                candidate.setInterviewReadyAt(Instant.now());
            }
            candidateRepo.save(candidate);

            Certificate cert = certificateRepo.findByCandidateId(cid).orElseGet(() -> {
                Certificate c = new Certificate();
                c.setCandidate(candidate);
                String shortRand = UUID.randomUUID().toString().substring(0, 6).toUpperCase();
                String code = String.format("FIC-%s-%d-%s",
                        candidate.getBank().getCode(), Year.now().getValue(), shortRand);
                c.setCertificateCode(code);
                c.setPdfS3Key("certificates/" + cid + "/" + code + ".pdf");
                c.setFinalScore(overall);
                return certificateRepo.save(c);
            });
            return Optional.of(cert);
        }

        candidateRepo.save(candidate);
        return Optional.empty();
    }
}
