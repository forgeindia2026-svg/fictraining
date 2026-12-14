package com.fic.training.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fic.training.entity.*;
import com.fic.training.repository.*;
import com.fic.training.service.AssessmentBankService;
import com.fic.training.service.CandidateWorkflowService;
import com.fic.training.service.CloudinaryStorageService;
import com.fic.training.service.LiveInterviewMonitorService;
import com.fic.training.service.S3MediaService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.multipart.MultipartFile;
import com.fic.training.service.ai.MockInterviewAiService;
import com.fic.training.service.ai.NeuralTtsService;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/candidate")
public class CandidateController {

    private final CandidateWorkflowService workflowService;
    private final AssessmentBankService assessmentBankService;
    private final S3MediaService s3MediaService;
    private final CloudinaryStorageService cloudinaryStorageService;
    private final LiveInterviewMonitorService liveMonitorService;
    private final MockInterviewAiService mockInterviewAiService;
    private final NeuralTtsService neuralTtsService;
    private final ObjectMapper objectMapper;
    private final TrainingModuleRepository moduleRepo;
    private final AssessmentAttemptRepository attemptRepo;
    private final MockInterviewRepository mockRepo;
    private final GroomingSubmissionRepository groomingRepo;
    private final NismSubmissionRepository nismRepo;
    private final CertificateRepository certificateRepo;
    private final double assessmentPassThreshold;

    public CandidateController(
            CandidateWorkflowService workflowService,
            AssessmentBankService assessmentBankService,
            S3MediaService s3MediaService,
            CloudinaryStorageService cloudinaryStorageService,
            LiveInterviewMonitorService liveMonitorService,
            MockInterviewAiService mockInterviewAiService,
            NeuralTtsService neuralTtsService,
            ObjectMapper objectMapper,
            TrainingModuleRepository moduleRepo,
            AssessmentAttemptRepository attemptRepo,
            MockInterviewRepository mockRepo,
            GroomingSubmissionRepository groomingRepo,
            NismSubmissionRepository nismRepo,
            CertificateRepository certificateRepo,
            @Value("${fic.scoring.assessment-pass-threshold:70.0}") double assessmentPassThreshold) {
        this.workflowService = workflowService;
        this.assessmentBankService = assessmentBankService;
        this.s3MediaService = s3MediaService;
        this.cloudinaryStorageService = cloudinaryStorageService;
        this.liveMonitorService = liveMonitorService;
        this.mockInterviewAiService = mockInterviewAiService;
        this.neuralTtsService = neuralTtsService;
        this.objectMapper = objectMapper;
        this.moduleRepo = moduleRepo;
        this.attemptRepo = attemptRepo;
        this.mockRepo = mockRepo;
        this.groomingRepo = groomingRepo;
        this.nismRepo = nismRepo;
        this.certificateRepo = certificateRepo;
        this.assessmentPassThreshold = assessmentPassThreshold;
    }

    public record AssessmentSubmitRequest(int correctAnswers, int totalQuestions) {}
    public record SelfIntroRequest(@NotBlank String script) {}
    public record MockInterviewRequest(
            double communicationScore,
            double domainScore,
            double confidenceScore,
            String feedback,
            String evaluationMode) {}
    public record AiEvaluateInterviewRequest(
            Map<String, String> questionAnswers,
            String recordingUrl,
            List<Map<String, Object>> snapshots) {}
    public record LiveStatusRequest(
            int currentTurn,
            int maxTurns,
            String currentQuestion,
            String phase,
            int elapsedSeconds,
            boolean recordingVideo,
            String snapshotBase64) {}
    public record CandidateSignalRequest(
            String watchSessionId,
            String answerSdp,
            String answerType,
            List<Map<String, Object>> iceCandidates) {}
    public record NextTurnRequest(
            List<Map<String, String>> history,
            int turnNumber,
            int maxTurns) {}
    public record SpeakRequest(@NotBlank String text) {}
    public record PresignedUploadRequest(@NotBlank String category, @NotBlank String fileName) {}
    public record GroomingSubmitRequest(@NotBlank String videoS3Key) {}
    public record NismSubmitRequest(
            @NotBlank String screenshotS3Key,
            String certificateNo,
            Double claimedScore) {}

    @GetMapping("/dashboard")
    public Map<String, Object> dashboard(Authentication auth) {
        CandidateProfile c = workflowService.getByLoginId(auth.getName());
        List<AssessmentAttempt> attempts = attemptRepo.findByCandidateIdOrderByAttemptNumberAsc(c.getId());
        List<MockInterview> mocks = mockRepo.findByCandidateIdOrderByCompletedAtDesc(c.getId());
        List<GroomingSubmission> groomings = groomingRepo.findByCandidateIdOrderBySubmittedAtDesc(c.getId());
        List<NismSubmission> nisms = nismRepo.findByCandidateIdOrderBySubmittedAtDesc(c.getId());
        Certificate cert = certificateRepo.findByCandidateId(c.getId()).orElse(null);

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("profile", c);
        res.put("assessmentAttempts", attempts);
        res.put("latestMockInterview", mocks.isEmpty() ? null : mocks.get(0));
        res.put("latestGroomingSubmission", groomings.isEmpty() ? null : groomings.get(0));
        res.put("latestNismSubmission", nisms.isEmpty() ? null : nisms.get(0));
        res.put("certificate", cert);
        return res;
    }

    public record BankPrepProgressRequest(
            List<String> completedModuleIds,
            List<String> watchedModuleIds,
            boolean allCompleted) {}
    public record StageChecklistsRequest(
            List<String> completedNismModuleIds,
            List<Integer> checkedGroomingItems) {}

    @PostMapping("/bank-prep/complete")
    public CandidateProfile completeBankPrep(Authentication auth) {
        return workflowService.completeBankPrep(auth.getName());
    }

    @PostMapping("/bank-prep/progress")
    public CandidateProfile saveBankPrepProgress(
            Authentication auth,
            @RequestBody BankPrepProgressRequest req) {
        return workflowService.saveBankPrepProgress(
                auth.getName(), req.completedModuleIds(), req.watchedModuleIds(), req.allCompleted());
    }

    @PostMapping("/stage-checklists")
    public CandidateProfile saveStageChecklists(
            Authentication auth,
            @RequestBody StageChecklistsRequest req) {
        return workflowService.saveStageChecklists(
                auth.getName(), req.completedNismModuleIds(), req.checkedGroomingItems());
    }

    @GetMapping("/modules")
    public List<TrainingModule> listCandidateModules(
            Authentication auth,
            @RequestParam(defaultValue = "BANK_PREP") String category) {
        CandidateProfile c = workflowService.getByLoginId(auth.getName());
        return moduleRepo.findByBankIdAndCategoryOrderByDayNumberAscSequenceOrderAsc(
                c.getBank().getId(), category.toUpperCase());
    }

    @GetMapping("/assessment")
    public Map<String, Object> getAssessmentPaper(Authentication auth) {
        CandidateProfile c = workflowService.getByLoginId(auth.getName());
        return assessmentBankService.buildCandidateAssessmentPaper(c.getBank(), assessmentPassThreshold);
    }

    @PostMapping("/assessments/submit")
    public AssessmentAttempt submitAssessment(
            Authentication auth,
            @RequestBody AssessmentSubmitRequest req) {
        return workflowService.submitAssessment(auth.getName(), req.correctAnswers(), req.totalQuestions());
    }

    @PutMapping("/self-intro")
    public CandidateProfile saveSelfIntro(
            Authentication auth,
            @Valid @RequestBody SelfIntroRequest req) {
        return workflowService.saveSelfIntro(auth.getName(), req.script());
    }

    @PostMapping("/mock-interviews/submit")
    public MockInterview submitMockInterview(
            Authentication auth,
            @RequestBody MockInterviewRequest req) {
        return workflowService.submitMockInterview(
                auth.getName(),
                req.communicationScore(),
                req.domainScore(),
                req.confidenceScore(),
                req.feedback(),
                req.evaluationMode());
    }

    @GetMapping("/mock-interviews/ai-status")
    public Map<String, Object> aiStatus() {
        return mockInterviewAiService.getAiStatus();
    }

    @PostMapping("/mock-interviews/generate-questions")
    public Map<String, Object> generateInterviewQuestions(Authentication auth) {
        return mockInterviewAiService.generateQuestionsForCandidate(auth.getName());
    }

    @PostMapping("/mock-interviews/next-turn")
    public Map<String, Object> nextInterviewTurn(
            Authentication auth,
            @RequestBody NextTurnRequest req) {
        int turn = Math.max(1, req.turnNumber());
        int maxTurns = req.maxTurns() <= 0 ? 4 : req.maxTurns();
        return mockInterviewAiService.nextConversationalTurn(auth.getName(), req.history(), turn, maxTurns);
    }

    @PostMapping(value = "/mock-interviews/speak", produces = "audio/mpeg")
    public ResponseEntity<byte[]> speakWithNeuralVoice(@Valid @RequestBody SpeakRequest req) {
        try {
            byte[] mp3 = neuralTtsService.synthesizeMp3(req.text());
            return ResponseEntity.ok()
                    .contentType(MediaType.parseMediaType("audio/mpeg"))
                    .body(mp3);
        } catch (Exception e) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Neural TTS unavailable: " + e.getMessage());
        }
    }

    @PostMapping("/mock-interviews/live-status")
    public Map<String, String> updateLiveInterviewStatus(
            Authentication auth,
            @RequestBody LiveStatusRequest req) {
        CandidateProfile c = workflowService.getByLoginId(auth.getName());
        liveMonitorService.updateSession(
                auth.getName(),
                c.getUser().getFullName(),
                c.getBank().getName(),
                req.currentTurn(),
                req.maxTurns(),
                req.currentQuestion(),
                req.phase(),
                req.elapsedSeconds(),
                req.recordingVideo(),
                req.snapshotBase64());
        return Map.of("status", "ok");
    }

    @DeleteMapping("/mock-interviews/live-status")
    public Map<String, String> clearLiveInterviewStatus(Authentication auth) {
        liveMonitorService.removeSession(auth.getName());
        return Map.of("status", "cleared");
    }

    @GetMapping("/mock-interviews/live-signal")
    public Map<String, Object> getLiveWebRtcSignal(Authentication auth) {
        return liveMonitorService.getSignalForCandidate(auth.getName());
    }

    @PostMapping("/mock-interviews/live-signal")
    public Map<String, String> postCandidateWebRtcSignal(
            Authentication auth,
            @RequestBody CandidateSignalRequest req) {
        liveMonitorService.setCandidateAnswer(
                auth.getName(),
                req.watchSessionId(),
                req.answerSdp(),
                req.answerType(),
                req.iceCandidates());
        return Map.of("status", "ok");
    }

    @PostMapping("/mock-interviews/evaluate")
    public MockInterview evaluateMockInterviewWithAi(
            Authentication auth,
            @RequestBody AiEvaluateInterviewRequest req) {
        if (req.questionAnswers() == null || req.questionAnswers().isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "questionAnswers must not be empty");
        }
        List<LiveInterviewMonitorService.SnapshotFrame> serverFrames =
                liveMonitorService.consumeSnapshots(auth.getName());
        String snapshotsJson = null;
        try {
            if (!serverFrames.isEmpty()) {
                snapshotsJson = objectMapper.writeValueAsString(serverFrames);
            } else if (req.snapshots() != null && !req.snapshots().isEmpty()) {
                snapshotsJson = objectMapper.writeValueAsString(req.snapshots());
            }
        } catch (Exception ignored) {}
        liveMonitorService.removeSession(auth.getName());
        return mockInterviewAiService.evaluateAndRecord(
                auth.getName(), req.questionAnswers(), req.recordingUrl(), snapshotsJson);
    }

    @PostMapping("/media/presigned-upload")
    public Map<String, String> presignedUpload(
            Authentication auth,
            @Valid @RequestBody PresignedUploadRequest req) {
        return s3MediaService.createPresignedUpload(req.category(), auth.getName(), req.fileName());
    }

    @PostMapping(value = "/media/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Map<String, String> uploadCandidateMedia(
            Authentication auth,
            @RequestParam(defaultValue = "grooming") String category,
            @RequestParam("file") MultipartFile file) {
        String provider = "CLOUDINARY";
        String mediaUrl = null;
        if (cloudinaryStorageService.isConfigured()) {
            try {
                String folder = "fic-training/candidates/"
                        + auth.getName().toLowerCase() + "/" + category.toLowerCase();
                String resourceHint = category.toLowerCase().contains("nism") ? "IMAGE" : "VIDEO";
                mediaUrl = cloudinaryStorageService.uploadFile(file, folder, resourceHint);
            } catch (Exception ignored) {
                mediaUrl = null;
            }
        }
        if (mediaUrl == null) {
            try {
                provider = "LOCAL";
                Files.createDirectories(PublicMediaController.UPLOAD_ROOT);
                String original = file.getOriginalFilename() == null ? "recording.webm" : file.getOriginalFilename();
                String safeName = UUID.randomUUID().toString().substring(0, 8) + "_"
                        + original.replaceAll("[^a-zA-Z0-9._-]", "_");
                Path dest = PublicMediaController.UPLOAD_ROOT.resolve(safeName).normalize();
                Files.copy(file.getInputStream(), dest, StandardCopyOption.REPLACE_EXISTING);
                mediaUrl = "/api/v1/public/media/" + safeName;
            } catch (Exception e) {
                throw new ResponseStatusException(
                        HttpStatus.INTERNAL_SERVER_ERROR, "Recording upload failed: " + e.getMessage());
            }
        }
        return Map.of("url", mediaUrl, "provider", provider);
    }

    @PostMapping("/grooming/submit")
    public GroomingSubmission submitGrooming(
            Authentication auth,
            @Valid @RequestBody GroomingSubmitRequest req) {
        return workflowService.submitGroomingVideo(auth.getName(), req.videoS3Key());
    }

    @PostMapping("/nism/submit")
    public NismSubmission submitNism(
            Authentication auth,
            @Valid @RequestBody NismSubmitRequest req) {
        return workflowService.submitNismResult(
                auth.getName(), req.screenshotS3Key(), req.certificateNo(), req.claimedScore());
    }

    @GetMapping("/certificate")
    public Certificate getCertificate(Authentication auth) {
        CandidateProfile c = workflowService.getByLoginId(auth.getName());
        return certificateRepo.findByCandidateId(c.getId())
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Certificate not yet generated"));
    }
}
