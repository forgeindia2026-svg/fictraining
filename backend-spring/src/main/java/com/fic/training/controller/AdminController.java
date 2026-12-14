package com.fic.training.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fic.training.entity.*;
import com.fic.training.model.Enums.ReviewStatus;
import com.fic.training.repository.*;
import com.fic.training.service.AssessmentBankService;
import com.fic.training.service.AssessmentPdfParserService;
import com.fic.training.service.CandidateWorkflowService;
import com.fic.training.service.CloudinaryStorageService;
import com.fic.training.service.LiveInterviewMonitorService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/admin")
public class AdminController {

    private final BankRepository bankRepo;
    private final TrainingModuleRepository moduleRepo;
    private final CandidateProfileRepository candidateRepo;
    private final GroomingSubmissionRepository groomingRepo;
    private final NismSubmissionRepository nismRepo;
    private final MockInterviewRepository mockInterviewRepo;
    private final MockInterviewQuestionRepository mockQuestionRepo;
    private final AssessmentAttemptRepository attemptRepo;
    private final CertificateRepository certificateRepo;
    private final CandidateWorkflowService workflowService;
    private final AssessmentBankService assessmentBankService;
    private final AssessmentPdfParserService assessmentPdfParserService;
    private final CloudinaryStorageService cloudinaryStorageService;
    private final LiveInterviewMonitorService liveMonitorService;
    private final ObjectMapper objectMapper;

    public AdminController(
            BankRepository bankRepo,
            TrainingModuleRepository moduleRepo,
            CandidateProfileRepository candidateRepo,
            GroomingSubmissionRepository groomingRepo,
            NismSubmissionRepository nismRepo,
            MockInterviewRepository mockInterviewRepo,
            MockInterviewQuestionRepository mockQuestionRepo,
            AssessmentAttemptRepository attemptRepo,
            CertificateRepository certificateRepo,
            CandidateWorkflowService workflowService,
            AssessmentBankService assessmentBankService,
            AssessmentPdfParserService assessmentPdfParserService,
            CloudinaryStorageService cloudinaryStorageService,
            LiveInterviewMonitorService liveMonitorService,
            ObjectMapper objectMapper) {
        this.bankRepo = bankRepo;
        this.moduleRepo = moduleRepo;
        this.candidateRepo = candidateRepo;
        this.groomingRepo = groomingRepo;
        this.nismRepo = nismRepo;
        this.mockInterviewRepo = mockInterviewRepo;
        this.mockQuestionRepo = mockQuestionRepo;
        this.attemptRepo = attemptRepo;
        this.certificateRepo = certificateRepo;
        this.workflowService = workflowService;
        this.assessmentBankService = assessmentBankService;
        this.assessmentPdfParserService = assessmentPdfParserService;
        this.cloudinaryStorageService = cloudinaryStorageService;
        this.liveMonitorService = liveMonitorService;
        this.objectMapper = objectMapper;
    }

    public record CreateBankRequest(
            @NotBlank String name,
            @NotBlank String code,
            @NotBlank String roleTitle,
            String description) {}

    public record OnboardCandidateRequest(
            @NotBlank String loginId,
            @NotBlank String password,
            @NotBlank String fullName,
            String email,
            String phone,
            @NotNull UUID bankId) {}

    public record ReviewDecisionRequest(
            boolean approve,
            Double score,
            String remarks) {}

    public record CreateModuleRequest(
            @NotNull UUID bankId,
            @NotBlank String category,
            int dayNumber,
            String dayTitle,
            @NotBlank String title,
            @NotBlank String contentType,
            @NotBlank String s3Key,
            String pdfS3Key,
            String thumbnailS3Key,
            int sequenceOrder,
            String demoQuestion,
            String demoOptionA,
            String demoOptionB,
            String demoOptionC,
            String demoOptionD,
            Integer demoCorrectIndex,
            String demoQuestionsJson) {}

    public record DemoQuestionItemDto(
            String question,
            String optionA,
            String optionB,
            String optionC,
            String optionD,
            Integer correctIndex) {}

    public record DemoQuestionRequest(
            String demoQuestion,
            String demoOptionA,
            String demoOptionB,
            String demoOptionC,
            String demoOptionD,
            Integer demoCorrectIndex,
            String demoQuestionsJson,
            List<DemoQuestionItemDto> questions) {}

    public record UpdateModuleDetailsRequest(
            UUID bankId,
            String category,
            Integer dayNumber,
            String dayTitle,
            String title) {}

    @GetMapping("/banks")
    public List<Bank> listBanks() {
        return bankRepo.findAll();
    }

    @PostMapping("/banks")
    public Bank createBank(@Valid @RequestBody CreateBankRequest req) {
        Bank bank = new Bank();
        bank.setName(req.name().trim());
        bank.setCode(req.code().trim().toUpperCase());
        bank.setRoleTitle(req.roleTitle().trim());
        bank.setDescription(req.description());
        return bankRepo.save(bank);
    }

    @GetMapping("/candidates")
    public List<CandidateProfile> listCandidates() {
        return candidateRepo.findAll();
    }

    @GetMapping("/candidates/{id}/progress")
    public Map<String, Object> getCandidateDetailedProgress(@PathVariable UUID id) {
        CandidateProfile c = candidateRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Candidate not found"));
        List<TrainingModule> bankLessons = moduleRepo
                .findByBankIdAndCategoryOrderByDayNumberAscSequenceOrderAsc(c.getBank().getId(), "BANK_PREP");
        List<AssessmentAttempt> attempts = attemptRepo.findByCandidateIdOrderByAttemptNumberAsc(c.getId());
        List<MockInterview> mocks = mockRepoListFor(c.getId());
        List<GroomingSubmission> groomings = groomingRepo.findByCandidateIdOrderBySubmittedAtDesc(c.getId());
        List<NismSubmission> nisms = nismRepo.findByCandidateIdOrderBySubmittedAtDesc(c.getId());
        Certificate cert = certificateRepo.findByCandidateId(c.getId()).orElse(null);

        Map<String, Object> res = new java.util.LinkedHashMap<>();
        res.put("profile", c);
        res.put("bankLessons", bankLessons);
        res.put("assessmentAttempts", attempts);
        res.put("mockInterviews", mocks);
        res.put("groomingSubmissions", groomings);
        res.put("nismSubmissions", nisms);
        res.put("certificate", cert);
        return res;
    }

    private List<MockInterview> mockRepoListFor(UUID candidateId) {
        return mockInterviewRepo.findByCandidateIdOrderByCompletedAtDesc(candidateId);
    }

    @PostMapping("/candidates")
    public CandidateProfile onboardCandidate(@Valid @RequestBody OnboardCandidateRequest req) {
        return workflowService.onboardCandidate(
                req.loginId(), req.password(), req.fullName(), req.email(), req.phone(), req.bankId());
    }

    public record ResetPasswordRequest(@NotBlank String password) {}
    public record UpdatePhoneLoginRequest(@NotBlank String phone) {}

    @PatchMapping("/candidates/{loginId}/password")
    public Map<String, String> resetCandidatePassword(
            @PathVariable String loginId,
            @Valid @RequestBody ResetPasswordRequest req) {
        workflowService.resetCandidatePassword(loginId, req.password());
        return Map.of("status", "ok", "loginId", loginId.trim().toUpperCase());
    }

    @PatchMapping("/candidates/{loginId}/phone")
    public Map<String, String> updateCandidatePhoneLogin(
            @PathVariable String loginId,
            @Valid @RequestBody UpdatePhoneLoginRequest req) {
        User updated = workflowService.updateCandidatePhoneLogin(loginId, req.phone());
        return Map.of("status", "ok", "loginId", updated.getLoginId(), "phone", updated.getPhone());
    }

    public record CreateMockQuestionRequest(
            @NotNull UUID bankId,
            String category,
            @NotBlank String questionText,
            String sampleAnswer,
            Integer sequenceOrder) {}

    public record UpdateMockQuestionRequest(
            String category,
            String questionText,
            String sampleAnswer,
            Integer sequenceOrder) {}

    @GetMapping("/mock-interviews")
    public List<MockInterview> listMockInterviews() {
        return mockInterviewRepo.findAllByOrderByCompletedAtDesc();
    }

    public record AdminOfferRequest(
            String watchSessionId,
            String sdp,
            String type,
            List<Map<String, Object>> iceCandidates) {}

    public record AdminIceRequest(
            String watchSessionId,
            Map<String, Object> candidate) {}

    @GetMapping("/mock-interviews/live")
    public List<LiveInterviewMonitorService.LiveSession> listLiveMockInterviews() {
        return liveMonitorService.listActiveSessions();
    }

    @PostMapping("/mock-interviews/live/{loginId}/offer")
    public Map<String, String> postAdminWebRtcOffer(
            @PathVariable String loginId,
            @RequestBody AdminOfferRequest req) {
        liveMonitorService.setAdminOffer(
                loginId, req.watchSessionId(), req.sdp(), req.type(), req.iceCandidates());
        return Map.of("status", "ok");
    }

    @PostMapping("/mock-interviews/live/{loginId}/ice")
    public Map<String, String> postAdminWebRtcIce(
            @PathVariable String loginId,
            @RequestBody AdminIceRequest req) {
        liveMonitorService.addAdminIce(loginId, req.watchSessionId(), req.candidate());
        return Map.of("status", "ok");
    }

    @GetMapping("/mock-interviews/live/{loginId}/signal")
    public Map<String, Object> getAdminWebRtcSignal(
            @PathVariable String loginId,
            @RequestParam(required = false) String watchSessionId) {
        return liveMonitorService.getSignalForAdmin(loginId, watchSessionId);
    }

    @GetMapping("/mock-questions")
    public List<MockInterviewQuestion> listMockQuestions(@RequestParam(required = false) UUID bankId) {
        if (bankId != null) {
            return mockQuestionRepo.findByBankIdOrderBySequenceOrderAscCreatedAtAsc(bankId);
        }
        return mockQuestionRepo.findAllByOrderBySequenceOrderAscCreatedAtAsc();
    }

    @PostMapping("/mock-questions")
    public MockInterviewQuestion createMockQuestion(@Valid @RequestBody CreateMockQuestionRequest req) {
        Bank bank = bankRepo.findById(req.bankId())
                .orElseThrow(() -> new IllegalArgumentException("Bank not found"));
        MockInterviewQuestion q = new MockInterviewQuestion();
        q.setBank(bank);
        q.setCategory(req.category() == null || req.category().trim().isEmpty()
                ? "Banking & HR"
                : req.category().trim());
        q.setQuestionText(req.questionText().trim());
        if (req.sampleAnswer() != null && !req.sampleAnswer().trim().isEmpty()) {
            q.setSampleAnswer(req.sampleAnswer().trim());
        }
        int nextOrder = req.sequenceOrder() != null && req.sequenceOrder() > 0
                ? req.sequenceOrder()
                : mockQuestionRepo.findByBankIdOrderBySequenceOrderAscCreatedAtAsc(bank.getId()).size() + 1;
        q.setSequenceOrder(nextOrder);
        return mockQuestionRepo.save(q);
    }

    @PatchMapping("/mock-questions/{id}")
    public MockInterviewQuestion updateMockQuestion(
            @PathVariable UUID id,
            @RequestBody UpdateMockQuestionRequest req) {
        MockInterviewQuestion q = mockQuestionRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Mock question not found"));
        if (req.category() != null && !req.category().trim().isEmpty()) {
            q.setCategory(req.category().trim());
        }
        if (req.questionText() != null && !req.questionText().trim().isEmpty()) {
            q.setQuestionText(req.questionText().trim());
        }
        if (req.sampleAnswer() != null) {
            String trimmed = req.sampleAnswer().trim();
            q.setSampleAnswer(trimmed.isEmpty() ? null : trimmed);
        }
        if (req.sequenceOrder() != null && req.sequenceOrder() > 0) {
            q.setSequenceOrder(req.sequenceOrder());
        }
        return mockQuestionRepo.save(q);
    }

    @DeleteMapping("/mock-questions/{id}")
    public void deleteMockQuestion(@PathVariable UUID id) {
        mockQuestionRepo.deleteById(id);
    }

    @GetMapping("/reviews/grooming")
    public List<GroomingSubmission> listPendingGrooming(
            @RequestParam(defaultValue = "PENDING") ReviewStatus status) {
        return groomingRepo.findByReviewStatusOrderBySubmittedAtAsc(status);
    }

    @PatchMapping("/reviews/grooming/{id}")
    public GroomingSubmission reviewGrooming(
            @PathVariable UUID id,
            @RequestBody ReviewDecisionRequest req) {
        return workflowService.reviewGrooming(id, req.approve(), req.score(), req.remarks());
    }

    @GetMapping("/reviews/nism")
    public List<NismSubmission> listPendingNism(
            @RequestParam(defaultValue = "PENDING") ReviewStatus status) {
        return nismRepo.findByVerificationStatusOrderBySubmittedAtAsc(status);
    }

    @PatchMapping("/reviews/nism/{id}")
    public NismSubmission verifyNism(
            @PathVariable UUID id,
            @RequestBody ReviewDecisionRequest req) {
        return workflowService.verifyNismResult(id, req.approve(), req.score(), req.remarks());
    }

    @GetMapping("/modules")
    public List<TrainingModule> listModules(@RequestParam(required = false) UUID bankId) {
        if (bankId != null) {
            return moduleRepo.findByBankIdOrderByDayNumberAscSequenceOrderAsc(bankId);
        }
        return moduleRepo.findAll();
    }

    @PostMapping("/modules")
    public TrainingModule createModule(@Valid @RequestBody CreateModuleRequest req) {
        Bank bank = bankRepo.findById(req.bankId())
                .orElseThrow(() -> new IllegalArgumentException("Bank not found"));
        TrainingModule m = new TrainingModule();
        m.setBank(bank);
        m.setCategory(req.category().trim().toUpperCase());
        m.setDayNumber(Math.max(1, req.dayNumber()));
        if (req.dayTitle() != null && !req.dayTitle().trim().isEmpty()) {
            m.setDayTitle(req.dayTitle().trim());
        }
        m.setTitle(req.title().trim());
        m.setContentType(req.contentType().trim().toUpperCase());
        m.setS3Key(req.s3Key().trim());
        if (req.pdfS3Key() != null && !req.pdfS3Key().trim().isEmpty()) {
            m.setPdfS3Key(req.pdfS3Key().trim());
        } else if ("PDF".equalsIgnoreCase(req.contentType().trim())) {
            m.setPdfS3Key(req.s3Key().trim());
        }
        if (req.thumbnailS3Key() != null && !req.thumbnailS3Key().trim().isEmpty()) {
            m.setThumbnailS3Key(req.thumbnailS3Key().trim());
        }
        m.setSequenceOrder(Math.max(1, req.sequenceOrder()));
        applyDemoQuestions(
                m,
                req.demoQuestionsJson(),
                null,
                req.demoQuestion(),
                req.demoOptionA(),
                req.demoOptionB(),
                req.demoOptionC(),
                req.demoOptionD(),
                req.demoCorrectIndex());
        return moduleRepo.save(m);
    }

    @PostMapping(value = "/modules/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public TrainingModule uploadModuleFile(
            @RequestParam UUID bankId,
            @RequestParam(defaultValue = "BANK_PREP") String category,
            @RequestParam(defaultValue = "1") int dayNumber,
            @RequestParam(required = false) String dayTitle,
            @RequestParam String title,
            @RequestParam(defaultValue = "VIDEO") String contentType,
            @RequestParam(required = false) String demoQuestion,
            @RequestParam(required = false) String demoOptionA,
            @RequestParam(required = false) String demoOptionB,
            @RequestParam(required = false) String demoOptionC,
            @RequestParam(required = false) String demoOptionD,
            @RequestParam(required = false) Integer demoCorrectIndex,
            @RequestParam(required = false) String demoQuestionsJson,
            @RequestParam(value = "file", required = false) MultipartFile file,
            @RequestParam(value = "pdfFile", required = false) MultipartFile pdfFile,
            @RequestParam(value = "thumbnail", required = false) MultipartFile thumbnail) {
        Bank bank = bankRepo.findById(bankId)
                .orElseThrow(() -> new IllegalArgumentException("Bank not found"));
        boolean hasMainFile = file != null && !file.isEmpty();
        boolean hasPdfFile = pdfFile != null && !pdfFile.isEmpty();
        if (!hasMainFile && !hasPdfFile) {
            throw new IllegalArgumentException("Upload at least a Video file or a PDF Study Guide.");
        }
        try {
            String folder = "fic-training/banks/" + bank.getCode().toLowerCase() + "/"
                    + category.trim().toLowerCase();

            String primaryUrl = null;
            String attachedPdfUrl = null;
            String effectiveType = contentType.trim().toUpperCase();

            if (hasMainFile) {
                boolean mainIsPdf = (file.getOriginalFilename() != null
                        && file.getOriginalFilename().toLowerCase().endsWith(".pdf"))
                        || "PDF".equals(effectiveType);
                if (mainIsPdf && !hasPdfFile) {
                    attachedPdfUrl = storeMediaAsset(file, folder + "/pdfs", "PDF");
                    primaryUrl = attachedPdfUrl;
                    effectiveType = "PDF";
                } else {
                    primaryUrl = storeMediaAsset(file, folder, "VIDEO");
                    effectiveType = "VIDEO";
                }
            }

            if (hasPdfFile) {
                attachedPdfUrl = storeMediaAsset(pdfFile, folder + "/pdfs", "PDF");
                if (primaryUrl == null) {
                    primaryUrl = attachedPdfUrl;
                    effectiveType = "PDF";
                }
            }

            String thumbUrl = null;
            if (thumbnail != null && !thumbnail.isEmpty()) {
                thumbUrl = storeMediaAsset(thumbnail, folder + "/thumbnails", "IMAGE");
            }

            TrainingModule m = new TrainingModule();
            m.setBank(bank);
            m.setCategory(category.trim().toUpperCase());
            m.setDayNumber(Math.max(1, dayNumber));
            if (dayTitle != null && !dayTitle.trim().isEmpty()) {
                m.setDayTitle(dayTitle.trim());
            }
            m.setTitle(title.trim());
            m.setContentType(effectiveType);
            m.setS3Key(primaryUrl);
            m.setPdfS3Key(attachedPdfUrl);
            m.setThumbnailS3Key(thumbUrl);
            m.setSequenceOrder(moduleRepo.findByBankIdOrderByDayNumberAscSequenceOrderAsc(bankId).size() + 1);
            applyDemoQuestions(
                    m,
                    demoQuestionsJson,
                    null,
                    demoQuestion,
                    demoOptionA,
                    demoOptionB,
                    demoOptionC,
                    demoOptionD,
                    demoCorrectIndex);
            return moduleRepo.save(m);
        } catch (Exception e) {
            throw new IllegalStateException("File upload failed: " + e.getMessage(), e);
        }
    }

    @PatchMapping("/modules/{id}")
    public TrainingModule updateModuleDetails(
            @PathVariable UUID id,
            @RequestBody UpdateModuleDetailsRequest req) {
        TrainingModule m = moduleRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Module not found"));
        if (req.bankId() != null) {
            Bank bank = bankRepo.findById(req.bankId())
                    .orElseThrow(() -> new IllegalArgumentException("Bank not found"));
            m.setBank(bank);
        }
        if (req.category() != null && !req.category().trim().isEmpty()) {
            m.setCategory(req.category().trim().toUpperCase());
        }
        if (req.dayNumber() != null && req.dayNumber() >= 1) {
            m.setDayNumber(req.dayNumber());
        }
        if (req.dayTitle() != null) {
            String trimmed = req.dayTitle().trim();
            m.setDayTitle(trimmed.isEmpty() ? null : trimmed);
        }
        if (req.title() != null && !req.title().trim().isEmpty()) {
            m.setTitle(req.title().trim());
        }
        return moduleRepo.save(m);
    }

    @PostMapping(value = "/modules/{id}/video", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public TrainingModule uploadModuleVideo(
            @PathVariable UUID id,
            @RequestParam("file") MultipartFile file,
            @RequestParam(value = "thumbnail", required = false) MultipartFile thumbnail) {
        TrainingModule m = moduleRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Module not found"));
        try {
            String folder = "fic-training/banks/" + m.getBank().getCode().toLowerCase() + "/"
                    + m.getCategory().toLowerCase();
            // Preserve existing PDF if this row was previously PDF-only
            if ("PDF".equalsIgnoreCase(m.getContentType())
                    && (m.getPdfS3Key() == null || m.getPdfS3Key().isBlank())
                    && m.getS3Key() != null && !m.getS3Key().isBlank()) {
                m.setPdfS3Key(m.getS3Key());
            }
            String videoUrl = storeMediaAsset(file, folder, "VIDEO");
            m.setS3Key(videoUrl);
            m.setContentType("VIDEO");
            if (thumbnail != null && !thumbnail.isEmpty()) {
                String thumbUrl = storeMediaAsset(thumbnail, folder + "/thumbnails", "IMAGE");
                m.setThumbnailS3Key(thumbUrl);
            }
            return moduleRepo.save(m);
        } catch (Exception e) {
            throw new IllegalStateException("Video upload failed: " + e.getMessage(), e);
        }
    }

    @PostMapping(value = "/modules/{id}/pdf", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public TrainingModule uploadModulePdf(
            @PathVariable UUID id,
            @RequestParam("pdfFile") MultipartFile pdfFile) {
        TrainingModule m = moduleRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Module not found"));
        try {
            String folder = "fic-training/banks/" + m.getBank().getCode().toLowerCase() + "/pdfs";
            String pdfUrl = storeMediaAsset(pdfFile, folder, "PDF");
            m.setPdfS3Key(pdfUrl);
            if (m.getS3Key() == null || m.getS3Key().isBlank()) {
                m.setS3Key(pdfUrl);
                m.setContentType("PDF");
            }
            return moduleRepo.save(m);
        } catch (Exception e) {
            throw new IllegalStateException("PDF upload failed: " + e.getMessage(), e);
        }
    }

    @PostMapping(value = "/modules/{id}/thumbnail", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public TrainingModule uploadModuleThumbnail(
            @PathVariable UUID id,
            @RequestParam("thumbnail") MultipartFile thumbnail) {
        TrainingModule m = moduleRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Module not found"));
        try {
            String folder = "fic-training/banks/" + m.getBank().getCode().toLowerCase() + "/thumbnails";
            String thumbUrl = storeMediaAsset(thumbnail, folder, "IMAGE");
            m.setThumbnailS3Key(thumbUrl);
            return moduleRepo.save(m);
        } catch (Exception e) {
            throw new IllegalStateException("Thumbnail upload failed: " + e.getMessage(), e);
        }
    }

    private String storeMediaAsset(MultipartFile file, String folder, String contentType) throws Exception {
        String mediaUrl = null;
        if (cloudinaryStorageService.isConfigured()) {
            try {
                mediaUrl = cloudinaryStorageService.uploadFile(file, folder, contentType);
            } catch (Exception ignored) {
                mediaUrl = null;
            }
        }
        if (mediaUrl == null) {
            Files.createDirectories(PublicMediaController.UPLOAD_ROOT);
            String original = file.getOriginalFilename() == null ? "material" : file.getOriginalFilename();
            String safeName = UUID.randomUUID().toString().substring(0, 8) + "_"
                    + original.replaceAll("[^a-zA-Z0-9._-]", "_");
            Path dest = PublicMediaController.UPLOAD_ROOT.resolve(safeName).normalize();
            Files.copy(file.getInputStream(), dest, StandardCopyOption.REPLACE_EXISTING);
            mediaUrl = "/api/v1/public/media/" + safeName;
        }
        return mediaUrl;
    }

    @PatchMapping("/modules/{id}/demo-question")
    public TrainingModule updateModuleDemoQuestion(
            @PathVariable UUID id,
            @RequestBody DemoQuestionRequest req) {
        TrainingModule m = moduleRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Module not found"));
        applyDemoQuestions(
                m,
                req.demoQuestionsJson(),
                req.questions(),
                req.demoQuestion(),
                req.demoOptionA(),
                req.demoOptionB(),
                req.demoOptionC(),
                req.demoOptionD(),
                req.demoCorrectIndex());
        return moduleRepo.save(m);
    }

    private void applyDemoQuestions(
            TrainingModule m,
            String rawQuestionsJson,
            List<DemoQuestionItemDto> dtoList,
            String singleQ,
            String optA,
            String optB,
            String optC,
            String optD,
            Integer correctIdx) {
        List<DemoQuestionItemDto> parsed = new java.util.ArrayList<>();
        if (dtoList != null && !dtoList.isEmpty()) {
            parsed.addAll(dtoList);
        } else if (rawQuestionsJson != null && !rawQuestionsJson.trim().isEmpty()) {
            try {
                List<DemoQuestionItemDto> fromJson = objectMapper.readValue(
                        rawQuestionsJson.trim(),
                        objectMapper.getTypeFactory().constructCollectionType(List.class, DemoQuestionItemDto.class));
                if (fromJson != null) {
                    parsed.addAll(fromJson);
                }
            } catch (Exception ignored) {
            }
        }

        List<DemoQuestionItemDto> cleaned = new java.util.ArrayList<>();
        for (DemoQuestionItemDto item : parsed) {
            if (item == null || item.question() == null || item.question().trim().isEmpty()) {
                continue;
            }
            String a = cleanOpt(item.optionA());
            String b = cleanOpt(item.optionB());
            String c = cleanOpt(item.optionC());
            String d = cleanOpt(item.optionD());
            int count = 0;
            if (a != null) count++;
            if (b != null) count++;
            if (c != null) count++;
            if (d != null) count++;
            if (count < 2) continue;
            int safeIdx = item.correctIndex() == null ? 0 : Math.max(0, Math.min(3, item.correctIndex()));
            cleaned.add(new DemoQuestionItemDto(item.question().trim(), a, b, c, d, safeIdx));
        }

        if (cleaned.isEmpty() && singleQ != null && !singleQ.trim().isEmpty()) {
            String a = cleanOpt(optA);
            String b = cleanOpt(optB);
            String c = cleanOpt(optC);
            String d = cleanOpt(optD);
            int safeIdx = correctIdx == null ? 0 : Math.max(0, Math.min(3, correctIdx));
            cleaned.add(new DemoQuestionItemDto(singleQ.trim(), a, b, c, d, safeIdx));
        }

        if (cleaned.isEmpty()) {
            m.setDemoQuestion(null);
            m.setDemoOptionA(null);
            m.setDemoOptionB(null);
            m.setDemoOptionC(null);
            m.setDemoOptionD(null);
            m.setDemoCorrectIndex(null);
            m.setDemoQuestionsJson(null);
            return;
        }

        DemoQuestionItemDto first = cleaned.get(0);
        m.setDemoQuestion(first.question());
        m.setDemoOptionA(first.optionA());
        m.setDemoOptionB(first.optionB());
        m.setDemoOptionC(first.optionC());
        m.setDemoOptionD(first.optionD());
        m.setDemoCorrectIndex(first.correctIndex());
        try {
            m.setDemoQuestionsJson(objectMapper.writeValueAsString(cleaned));
        } catch (Exception e) {
            m.setDemoQuestionsJson(null);
        }
    }

    private String cleanOpt(String val) {
        if (val == null || val.trim().isEmpty()) return null;
        return val.trim();
    }

    public record AssessmentConfigRequest(int questionCount, int timerMinutes) {}
    public record BulkAssessmentQuestionsRequest(
            @NotNull UUID bankId,
            boolean replaceExisting,
            @NotNull List<AssessmentBankService.QuestionPayload> questions) {}
    public record SingleAssessmentQuestionRequest(
            @NotNull UUID bankId,
            @NotBlank String question,
            @NotBlank String optionA,
            @NotBlank String optionB,
            String optionC,
            String optionD,
            Integer correctIndex) {}

    @PatchMapping("/banks/{bankId}/assessment-config")
    public Bank updateBankAssessmentConfig(
            @PathVariable UUID bankId,
            @RequestBody AssessmentConfigRequest req) {
        return assessmentBankService.updateAssessmentConfig(bankId, req.questionCount(), req.timerMinutes());
    }

    @GetMapping("/assessment-questions")
    public Map<String, Object> listAssessmentQuestions(@RequestParam UUID bankId) {
        Bank bank = assessmentBankService.requireBank(bankId);
        List<AssessmentQuestion> questions = assessmentBankService.listForBank(bankId);
        Map<String, Object> res = new java.util.LinkedHashMap<>();
        res.put("bankId", bank.getId());
        res.put("bankName", bank.getName());
        res.put("assessmentQuestionCount", bank.getAssessmentQuestionCount());
        res.put("assessmentTimerMinutes", bank.getAssessmentTimerMinutes());
        res.put("questions", questions);
        return res;
    }

    @PostMapping(value = "/assessment-questions/parse-pdf", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public AssessmentPdfParserService.ParseResult parseAssessmentPdf(
            @RequestParam("file") MultipartFile file) throws Exception {
        return assessmentPdfParserService.parsePdf(file.getBytes());
    }

    @PostMapping("/assessment-questions/bulk")
    public Map<String, Object> saveBulkAssessmentQuestions(
            @Valid @RequestBody BulkAssessmentQuestionsRequest req) {
        List<AssessmentQuestion> saved = assessmentBankService.saveBulk(
                req.bankId(), req.replaceExisting(), req.questions());
        return Map.of("savedCount", saved.size(), "questions", saved);
    }

    @PostMapping("/assessment-questions")
    public AssessmentQuestion createAssessmentQuestion(
            @Valid @RequestBody SingleAssessmentQuestionRequest req) {
        return assessmentBankService.createSingle(
                req.bankId(),
                new AssessmentBankService.QuestionPayload(
                        req.question(), req.optionA(), req.optionB(), req.optionC(), req.optionD(), req.correctIndex()));
    }

    @PatchMapping("/assessment-questions/{id}")
    public AssessmentQuestion updateAssessmentQuestion(
            @PathVariable UUID id,
            @RequestBody AssessmentBankService.QuestionPayload req) {
        return assessmentBankService.updateSingle(id, req);
    }

    @DeleteMapping("/assessment-questions/{id}")
    public void deleteAssessmentQuestion(@PathVariable UUID id) {
        assessmentBankService.deleteSingle(id);
    }

    @DeleteMapping("/assessment-questions/bank/{bankId}")
    public void clearBankAssessmentQuestions(@PathVariable UUID bankId) {
        assessmentBankService.clearBank(bankId);
    }

    @DeleteMapping("/modules/{id}")
    public void deleteModule(@PathVariable UUID id) {
        moduleRepo.deleteById(id);
    }
}
