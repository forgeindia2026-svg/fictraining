package com.fic.training;

import static org.assertj.core.api.Assertions.assertThat;

import com.fic.training.entity.*;
import com.fic.training.model.Enums.ReadinessStatus;
import com.fic.training.model.Enums.TrainingStage;
import com.fic.training.repository.BankRepository;
import com.fic.training.repository.CertificateRepository;
import com.fic.training.service.CandidateWorkflowService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

@SpringBootTest
@ActiveProfiles("test")
class ScoringAndWorkflowTest {

    @Autowired
    private BankRepository bankRepo;

    @Autowired
    private CertificateRepository certificateRepo;

    @Autowired
    private CandidateWorkflowService workflowService;

    @Test
    void fullCandidateJourneyReachesInterviewReadyAndGeneratesCertificate() {
        Bank hdfc = bankRepo.findByCodeIgnoreCase("HDFC").orElseThrow();

        // 1-2. Admin onboards candidate for HDFC Bank
        CandidateProfile candidate = workflowService.onboardCandidate(
                "FIC-HDFC-2026-99",
                "hdfc@123",
                "Arun Kumar S",
                "arun@fictraining.in",
                "+919840122450",
                hdfc.getId());
        assertThat(candidate.getCurrentStage()).isEqualTo(TrainingStage.BANK_PREP);

        // 4. Day 1-2 bank preparation complete
        candidate = workflowService.completeBankPrep("FIC-HDFC-2026-99");
        assertThat(candidate.getCurrentStage()).isEqualTo(TrainingStage.ASSESSMENT);

        // 5-7. Assessment fail -> retry -> pass
        AssessmentAttempt fail = workflowService.submitAssessment("FIC-HDFC-2026-99", 2, 5);
        assertThat(fail.isPassed()).isFalse();

        AssessmentAttempt pass = workflowService.submitAssessment("FIC-HDFC-2026-99", 4, 5);
        assertThat(pass.isPassed()).isTrue();
        assertThat(pass.getScorePercent().doubleValue()).isEqualTo(80.0);

        // 8. Self Introduction
        candidate = workflowService.saveSelfIntro(
                "FIC-HDFC-2026-99",
                "Good morning, I am Arun Kumar, excited to build my retail banking career at HDFC Bank.");
        assertThat(candidate.getCurrentStage()).isEqualTo(TrainingStage.MOCK_INTERVIEW);

        // 9. AI Mock Interview
        MockInterview mock = workflowService.submitMockInterview(
                "FIC-HDFC-2026-99", 85.0, 90.0, 80.0, "Strong retail banking clarity.", "RUBRIC");
        assertThat(mock.isPassed()).isTrue();

        // 10-11. Grooming video upload + Admin approval
        GroomingSubmission grooming = workflowService.submitGroomingVideo(
                "FIC-HDFC-2026-99", "candidates/FIC-HDFC-2026-99/grooming/intro.mp4");
        workflowService.reviewGrooming(grooming.getId(), true, 90.0, "Crisp formal attire.");

        // 12-14. NISM screenshot upload + Admin verification
        NismSubmission nism = workflowService.submitNismResult(
                "FIC-HDFC-2026-99",
                "candidates/FIC-HDFC-2026-99/nism/scorecard.png",
                "NISM-VA-2026-8812",
                84.0);
        workflowService.verifyNismResult(nism.getId(), true, 84.0, "Verified against NISM portal.");

        // 15-17. Overall score, Interview Ready, and Certificate
        CandidateProfile finalProfile = workflowService.getByLoginId("FIC-HDFC-2026-99");
        assertThat(finalProfile.getReadinessStatus()).isEqualTo(ReadinessStatus.INTERVIEW_READY);
        assertThat(finalProfile.getCurrentStage()).isEqualTo(TrainingStage.COMPLETED);
        assertThat(finalProfile.getOverallScore().doubleValue()).isGreaterThanOrEqualTo(70.0);

        Certificate cert = certificateRepo.findByCandidateId(finalProfile.getId()).orElseThrow();
        assertThat(cert.getCertificateCode()).startsWith("FIC-HDFC-");
    }
}
