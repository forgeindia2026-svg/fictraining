package com.fic.training.service;

import com.fic.training.entity.*;
import com.fic.training.model.Enums.*;
import com.fic.training.repository.*;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CandidateWorkflowService {

    private final UserRepository userRepo;
    private final BankRepository bankRepo;
    private final CandidateProfileRepository candidateRepo;
    private final AssessmentAttemptRepository attemptRepo;
    private final MockInterviewRepository mockRepo;
    private final GroomingSubmissionRepository groomingRepo;
    private final NismSubmissionRepository nismRepo;
    private final ScoringService scoringService;
    private final PasswordEncoder passwordEncoder;
    private final double assessmentPassThreshold;
    private final double mockPassThreshold;

    public CandidateWorkflowService(
            UserRepository userRepo,
            BankRepository bankRepo,
            CandidateProfileRepository candidateRepo,
            AssessmentAttemptRepository attemptRepo,
            MockInterviewRepository mockRepo,
            GroomingSubmissionRepository groomingRepo,
            NismSubmissionRepository nismRepo,
            ScoringService scoringService,
            PasswordEncoder passwordEncoder,
            @Value("${fic.scoring.assessment-pass-threshold:70.0}") double assessmentPassThreshold,
            @Value("${fic.scoring.mock-pass-threshold:65.0}") double mockPassThreshold) {
        this.userRepo = userRepo;
        this.bankRepo = bankRepo;
        this.candidateRepo = candidateRepo;
        this.attemptRepo = attemptRepo;
        this.mockRepo = mockRepo;
        this.groomingRepo = groomingRepo;
        this.nismRepo = nismRepo;
        this.scoringService = scoringService;
        this.passwordEncoder = passwordEncoder;
        this.assessmentPassThreshold = assessmentPassThreshold;
        this.mockPassThreshold = mockPassThreshold;
    }

    @Transactional
    public CandidateProfile onboardCandidate(
            String loginId,
            String rawPassword,
            String fullName,
            String email,
            String phone,
            UUID bankId) {
        String normalizedLoginId = loginId.trim().toUpperCase();
        if (userRepo.existsByLoginId(normalizedLoginId)) {
            throw new IllegalArgumentException("Phone Number / Login ID already registered: " + normalizedLoginId);
        }
        String phoneDigits = normalizePhoneDigits(phone);
        if (phoneDigits.length() >= 10) {
            for (User existing : userRepo.findAll()) {
                if (existing.getPhone() != null
                        && phoneDigits.equals(normalizePhoneDigits(existing.getPhone()))) {
                    throw new IllegalArgumentException(
                            "A candidate with phone number " + phoneDigits + " is already registered.");
                }
            }
        }
        Bank bank = bankRepo.findById(bankId)
                .orElseThrow(() -> new IllegalArgumentException("Bank not found: " + bankId));

        User user = new User();
        user.setLoginId(normalizedLoginId);
        user.setPasswordHash(passwordEncoder.encode(rawPassword));
        user.setFullName(fullName);
        user.setEmail(email);
        user.setPhone(phone);
        user.setRole(UserRole.CANDIDATE);
        userRepo.save(user);

        CandidateProfile profile = new CandidateProfile();
        profile.setUser(user);
        profile.setBank(bank);
        profile.setCurrentStage(TrainingStage.BANK_PREP);
        profile.setReadinessStatus(ReadinessStatus.IN_PROGRESS);
        return candidateRepo.save(profile);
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

    public CandidateProfile getByLoginId(String loginId) {
        return candidateRepo.findByUserLoginId(loginId)
                .orElseThrow(() -> new IllegalArgumentException("Candidate not found: " + loginId));
    }

    @Transactional
    public void resetCandidatePassword(String loginId, String newRawPassword) {
        User user = userRepo.findByLoginId(loginId.trim().toUpperCase())
                .orElseThrow(() -> new IllegalArgumentException("Candidate user not found: " + loginId));
        user.setPasswordHash(passwordEncoder.encode(newRawPassword.trim()));
        userRepo.save(user);
    }

    @Transactional
    public User updateCandidatePhoneLogin(String currentLoginId, String rawPhone) {
        User user = userRepo.findByLoginId(currentLoginId.trim().toUpperCase())
                .orElseThrow(() -> new IllegalArgumentException("Candidate user not found: " + currentLoginId));
        String digits = normalizePhoneDigits(rawPhone);
        if (digits.length() < 10) {
            throw new IllegalArgumentException("Please enter a valid 10-digit mobile number.");
        }
        for (User existing : userRepo.findAll()) {
            if (!existing.getId().equals(user.getId())) {
                if (digits.equalsIgnoreCase(existing.getLoginId())
                        || (existing.getPhone() != null && digits.equals(normalizePhoneDigits(existing.getPhone())))) {
                    throw new IllegalArgumentException("Mobile number " + digits + " is already assigned to another candidate.");
                }
            }
        }
        user.setLoginId(digits);
        user.setPhone(digits);
        return userRepo.save(user);
    }

    @Transactional
    public CandidateProfile completeBankPrep(String loginId) {
        CandidateProfile c = getByLoginId(loginId);
        c.setBankPrepCompleted(true);
        if (c.getCurrentStage() == TrainingStage.BANK_PREP) {
            c.setCurrentStage(TrainingStage.ASSESSMENT);
        }
        return candidateRepo.save(c);
    }

    @Transactional
    public CandidateProfile saveBankPrepProgress(String loginId, List<String> completedIds, boolean allDone) {
        return saveBankPrepProgress(loginId, completedIds, null, allDone);
    }

    /**
     * Persist per-module Bank Prep completion & video watch flags across devices.
     */
    @Transactional
    public CandidateProfile saveBankPrepProgress(
            String loginId,
            List<String> completedIds,
            List<String> watchedIds,
            boolean allDone) {
        CandidateProfile c = getByLoginId(loginId);
        if (completedIds != null) {
            c.setCompletedModuleIds(joinDistinctCsv(completedIds));
        }
        if (watchedIds != null) {
            c.setWatchedModuleIds(joinDistinctCsv(watchedIds));
        }
        if (allDone) {
            c.setBankPrepCompleted(true);
            if (c.getCurrentStage() == TrainingStage.BANK_PREP) {
                c.setCurrentStage(TrainingStage.ASSESSMENT);
            }
        }
        return candidateRepo.save(c);
    }

    /**
     * Persist NISM study module & Grooming checklist items so switching phones preserves checkmarks.
     */
    @Transactional
    public CandidateProfile saveStageChecklists(
            String loginId,
            List<String> completedNismModuleIds,
            List<Integer> checkedGroomingItems) {
        CandidateProfile c = getByLoginId(loginId);
        if (completedNismModuleIds != null) {
            c.setCompletedNismModuleIds(joinDistinctCsv(completedNismModuleIds));
        }
        if (checkedGroomingItems != null) {
            List<String> indexStrings = checkedGroomingItems.stream()
                    .filter(i -> i != null && i >= 0)
                    .map(String::valueOf)
                    .toList();
            c.setCheckedGroomingItems(joinDistinctCsv(indexStrings));
        }
        return candidateRepo.save(c);
    }

    private static String joinDistinctCsv(List<String> values) {
        if (values == null || values.isEmpty()) return null;
        return values.stream()
                .filter(s -> s != null && !s.trim().isEmpty())
                .map(String::trim)
                .distinct()
                .reduce((a, b) -> a + "," + b)
                .orElse(null);
    }

    @Transactional
    public AssessmentAttempt submitAssessment(String loginId, int correctAnswers, int totalQuestions) {
        CandidateProfile c = getByLoginId(loginId);
        if (!c.isBankPrepCompleted()) {
            throw new IllegalStateException("Complete Day 1-2 Bank Preparation before taking the assessment.");
        }
        if (totalQuestions <= 0) {
            throw new IllegalArgumentException("totalQuestions must be > 0");
        }
        List<AssessmentAttempt> prior = attemptRepo.findByCandidateIdOrderByAttemptNumberAsc(c.getId());
        BigDecimal percent = BigDecimal.valueOf(correctAnswers * 100.0 / totalQuestions)
                .setScale(2, RoundingMode.HALF_UP);
        boolean passed = percent.doubleValue() >= assessmentPassThreshold;

        AssessmentAttempt attempt = new AssessmentAttempt();
        attempt.setCandidate(c);
        attempt.setAttemptNumber(prior.size() + 1);
        attempt.setCorrectAnswers(correctAnswers);
        attempt.setTotalQuestions(totalQuestions);
        attempt.setScorePercent(percent);
        attempt.setPassed(passed);
        attemptRepo.save(attempt);

        if (passed && c.getCurrentStage() == TrainingStage.ASSESSMENT) {
            c.setCurrentStage(TrainingStage.SELF_INTRO);
            candidateRepo.save(c);
        }
        return attempt;
    }

    @Transactional
    public CandidateProfile saveSelfIntro(String loginId, String script) {
        CandidateProfile c = getByLoginId(loginId);
        if (c.getCurrentStage().ordinal() < TrainingStage.SELF_INTRO.ordinal()) {
            throw new IllegalStateException("Pass the Bank Assessment to unlock Self Introduction.");
        }
        c.setSelfIntroScript(script.trim());
        if (c.getCurrentStage() == TrainingStage.SELF_INTRO) {
            c.setCurrentStage(TrainingStage.MOCK_INTERVIEW);
        }
        return candidateRepo.save(c);
    }

    public MockInterview submitMockInterview(
            String loginId,
            double communicationScore,
            double domainScore,
            double confidenceScore,
            String feedback,
            String evaluationMode) {
        return submitMockInterview(
                loginId, communicationScore, domainScore, confidenceScore, feedback, evaluationMode, null, null, null);
    }

    @Transactional
    public MockInterview submitMockInterview(
            String loginId,
            double communicationScore,
            double domainScore,
            double confidenceScore,
            String feedback,
            String evaluationMode,
            String analysisJson,
            String recordingUrl,
            String snapshotsJson) {
        CandidateProfile c = getByLoginId(loginId);
        if (c.getCurrentStage().ordinal() < TrainingStage.MOCK_INTERVIEW.ordinal()) {
            throw new IllegalStateException("Complete Self Introduction to unlock Mock Interview.");
        }
        BigDecimal overall = BigDecimal.valueOf(
                        (communicationScore * 0.35) + (domainScore * 0.40) + (confidenceScore * 0.25))
                .setScale(2, RoundingMode.HALF_UP);
        boolean passed = overall.doubleValue() >= mockPassThreshold;

        MockInterview mi = new MockInterview();
        mi.setCandidate(c);
        mi.setEvaluationMode(evaluationMode == null ? "RUBRIC" : evaluationMode);
        mi.setCommunicationScore(BigDecimal.valueOf(communicationScore).setScale(2, RoundingMode.HALF_UP));
        mi.setDomainScore(BigDecimal.valueOf(domainScore).setScale(2, RoundingMode.HALF_UP));
        mi.setConfidenceScore(BigDecimal.valueOf(confidenceScore).setScale(2, RoundingMode.HALF_UP));
        mi.setOverallScore(overall);
        mi.setPassed(passed);
        mi.setFeedback(feedback);
        mi.setAnalysisJson(analysisJson);
        if (recordingUrl != null && !recordingUrl.trim().isEmpty()) {
            mi.setRecordingUrl(recordingUrl.trim());
        }
        if (snapshotsJson != null && !snapshotsJson.trim().isEmpty()) {
            mi.setSnapshotsJson(snapshotsJson);
        }
        mockRepo.save(mi);

        if (passed && c.getCurrentStage() == TrainingStage.MOCK_INTERVIEW) {
            c.setCurrentStage(TrainingStage.GROOMING);
            candidateRepo.save(c);
        }
        return mi;
    }

    @Transactional
    public GroomingSubmission submitGroomingVideo(String loginId, String videoS3Key) {
        CandidateProfile c = getByLoginId(loginId);
        if (c.getCurrentStage().ordinal() < TrainingStage.GROOMING.ordinal()) {
            throw new IllegalStateException("Pass Mock Interview to unlock Grooming.");
        }
        GroomingSubmission sub = new GroomingSubmission();
        sub.setCandidate(c);
        sub.setVideoS3Key(videoS3Key);
        sub.setReviewStatus(ReviewStatus.PENDING);
        return groomingRepo.save(sub);
    }

    @Transactional
    public GroomingSubmission reviewGrooming(UUID submissionId, boolean approve, Double score, String remarks) {
        GroomingSubmission sub = groomingRepo.findById(submissionId)
                .orElseThrow(() -> new IllegalArgumentException("Grooming submission not found"));
        sub.setReviewStatus(approve ? ReviewStatus.APPROVED : ReviewStatus.REJECTED);
        sub.setScore(approve && score != null ? BigDecimal.valueOf(score).setScale(2, RoundingMode.HALF_UP) : null);
        sub.setReviewerRemarks(remarks);
        sub.setReviewedAt(Instant.now());
        groomingRepo.save(sub);

        if (approve) {
            CandidateProfile c = sub.getCandidate();
            if (c.getCurrentStage() == TrainingStage.GROOMING) {
                c.setCurrentStage(TrainingStage.NISM);
                candidateRepo.save(c);
            }
        }
        return sub;
    }

    @Transactional
    public NismSubmission submitNismResult(
            String loginId,
            String screenshotS3Key,
            String certificateNo,
            Double claimedScore) {
        CandidateProfile c = getByLoginId(loginId);
        if (c.getCurrentStage().ordinal() < TrainingStage.NISM.ordinal()) {
            throw new IllegalStateException("Grooming video must be approved before submitting NISM results.");
        }
        NismSubmission sub = new NismSubmission();
        sub.setCandidate(c);
        sub.setScreenshotS3Key(screenshotS3Key);
        sub.setCertificateNo(certificateNo);
        sub.setClaimedScore(claimedScore != null ? BigDecimal.valueOf(claimedScore).setScale(2, RoundingMode.HALF_UP) : null);
        sub.setVerificationStatus(ReviewStatus.PENDING);
        return nismRepo.save(sub);
    }

    @Transactional
    public NismSubmission verifyNismResult(UUID submissionId, boolean approve, Double verifiedScore, String remarks) {
        NismSubmission sub = nismRepo.findById(submissionId)
                .orElseThrow(() -> new IllegalArgumentException("NISM submission not found"));
        sub.setVerificationStatus(approve ? ReviewStatus.APPROVED : ReviewStatus.REJECTED);
        sub.setVerifiedScore(approve && verifiedScore != null
                ? BigDecimal.valueOf(verifiedScore).setScale(2, RoundingMode.HALF_UP)
                : null);
        sub.setReviewerRemarks(remarks);
        sub.setVerifiedAt(Instant.now());
        nismRepo.save(sub);

        if (approve) {
            scoringService.evaluateAndPromoteIfReady(sub.getCandidate());
        }
        return sub;
    }
}
