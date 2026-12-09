package com.fic.training.service.ai;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fic.training.entity.CandidateProfile;
import com.fic.training.entity.MockInterview;
import com.fic.training.entity.MockInterviewQuestion;
import com.fic.training.repository.MockInterviewQuestionRepository;
import com.fic.training.service.CandidateWorkflowService;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class MockInterviewAiService {

    private static final Logger log = LoggerFactory.getLogger(MockInterviewAiService.class);

    private final OllamaInterviewEvaluationProvider ollamaProvider;
    private final RubricInterviewEvaluationProvider rubricProvider;
    private final CandidateWorkflowService workflowService;
    private final MockInterviewQuestionRepository mockQuestionRepo;
    private final ObjectMapper objectMapper;
    private final String configuredProvider;

    public MockInterviewAiService(
            OllamaInterviewEvaluationProvider ollamaProvider,
            RubricInterviewEvaluationProvider rubricProvider,
            CandidateWorkflowService workflowService,
            MockInterviewQuestionRepository mockQuestionRepo,
            ObjectMapper objectMapper,
            @Value("${fic.ai.provider:ollama}") String configuredProvider) {
        this.ollamaProvider = ollamaProvider;
        this.rubricProvider = rubricProvider;
        this.workflowService = workflowService;
        this.mockQuestionRepo = mockQuestionRepo;
        this.objectMapper = objectMapper;
        this.configuredProvider = configuredProvider;
    }

    public Map<String, Object> getAiStatus() {
        boolean ollamaOnline = ollamaProvider.isHealthy();
        Map<String, Object> status = new LinkedHashMap<>();
        status.put("configuredProvider", configuredProvider);
        status.put("ollamaBaseUrl", ollamaProvider.getBaseUrl());
        status.put("ollamaModel", ollamaProvider.getModel());
        status.put("ollamaOnline", ollamaOnline);
        status.put("activeEngine",
                "ollama".equalsIgnoreCase(configuredProvider) && ollamaOnline
                        ? "OLLAMA:" + ollamaProvider.getModel()
                        : "RUBRIC_FALLBACK");
        return status;
    }

    public Map<String, Object> generateQuestionsForCandidate(String loginId) {
        CandidateProfile candidate = workflowService.getByLoginId(loginId);
        String bankName = candidate.getBank().getName();
        List<MockInterviewQuestion> adminQuestions =
                mockQuestionRepo.findByBankIdOrderBySequenceOrderAscCreatedAtAsc(candidate.getBank().getId());

        if (!adminQuestions.isEmpty()) {
            List<Map<String, String>> mapped = adminQuestions.stream()
                    .map(q -> {
                        Map<String, String> item = new LinkedHashMap<>();
                        item.put("id", q.getId().toString());
                        item.put("category", q.getCategory());
                        item.put("question", q.getQuestionText());
                        item.put("sampleAnswer", q.getSampleAnswer() != null ? q.getSampleAnswer() : "");
                        return item;
                    })
                    .toList();
            Map<String, Object> res = new LinkedHashMap<>();
            res.put("bankName", bankName);
            res.put("engine", "ADMIN_QUESTION_BANK");
            res.put("questions", mapped);
            return res;
        }

        String engine = "CURATED_FALLBACK";
        java.util.List<Map<String, String>> questions;

        if ("ollama".equalsIgnoreCase(configuredProvider)) {
            try {
                questions = ollamaProvider.generateQuestions(bankName, candidate.getSelfIntroScript());
                engine = "OLLAMA:" + ollamaProvider.getModel();
            } catch (Exception e) {
                log.warn("Ollama question generation unavailable ({}), using curated questions.", e.getMessage());
                questions = defaultQuestions(bankName);
            }
        } else {
            questions = defaultQuestions(bankName);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("bankName", bankName);
        res.put("engine", engine);
        res.put("questions", questions);
        return res;
    }

    public Map<String, Object> nextConversationalTurn(
            String loginId,
            java.util.List<Map<String, String>> history,
            int turnNumber,
            int maxTurns) {
        CandidateProfile candidate = workflowService.getByLoginId(loginId);
        String bankName = candidate.getBank().getName();
        String candidateName = candidate.getUser().getFullName();
        String firstName = candidateName.split("\\s+")[0];

        // Priority 1: Admin-uploaded Mock Interview Questions for this candidate's Bank
        List<MockInterviewQuestion> adminQuestions =
                mockQuestionRepo.findByBankIdOrderBySequenceOrderAscCreatedAtAsc(candidate.getBank().getId());
        if (!adminQuestions.isEmpty()) {
            int idx = Math.max(0, Math.min(turnNumber - 1, adminQuestions.size() - 1));
            MockInterviewQuestion q = adminQuestions.get(idx);
            String rawQuestion = q.getQuestionText().trim();
            String spokenReply = turnNumber == 1
                    ? "Hello " + firstName + ", welcome to your " + bankName + " interview. " + rawQuestion
                    : "Thank you, " + firstName + ". Next question: " + rawQuestion;

            Map<String, Object> res = new LinkedHashMap<>();
            res.put("turnNumber", turnNumber);
            res.put("maxTurns", adminQuestions.size());
            res.put("category", q.getCategory());
            res.put("reply", spokenReply);
            res.put("engine", "ADMIN_QUESTION_BANK");
            return res;
        }

        String engine = "CURATED_FALLBACK";
        String reply;

        if ("ollama".equalsIgnoreCase(configuredProvider)) {
            try {
                String generated = ollamaProvider.generateNextConversationalTurn(
                        bankName,
                        candidateName,
                        candidate.getSelfIntroScript(),
                        history == null ? java.util.List.of() : history,
                        turnNumber,
                        maxTurns);
                if (isValidInterviewerQuestion(generated)) {
                    reply = generated;
                    engine = "OLLAMA:" + ollamaProvider.getModel();
                } else {
                    log.warn("Ollama reply lacked a direct HR question ('{}'), enforcing bank question.", generated);
                    reply = fallbackTurnPrompt(bankName, candidateName, turnNumber);
                    engine = "OLLAMA+HR_GUARD";
                }
            } catch (Exception e) {
                log.warn("Ollama next-turn unavailable ({}), using curated prompt.", e.getMessage());
                reply = fallbackTurnPrompt(bankName, candidateName, turnNumber);
            }
        } else {
            reply = fallbackTurnPrompt(bankName, candidateName, turnNumber);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("turnNumber", turnNumber);
        res.put("maxTurns", maxTurns);
        res.put("reply", reply);
        res.put("engine", engine);
        return res;
    }

    private boolean isValidInterviewerQuestion(String text) {
        if (text == null || text.trim().length() < 20) return false;
        String lower = text.toLowerCase();
        if (lower.contains("thank you for having me") || lower.contains("i am excited to join")) {
            return false;
        }
        return text.contains("?");
    }

    private String fallbackTurnPrompt(String bankName, String candidateName, int turnNumber) {
        String firstName = candidateName.split("\\s+")[0];
        return switch (turnNumber) {
            case 1 -> "Hello " + firstName + ", welcome to your " + bankName
                    + " mock interview. Could you please introduce yourself and share why you want to build a career in retail banking?";
            case 2 -> "Thank you for sharing that, " + firstName
                    + ". How would you clearly explain the difference between a Savings Account, a Current Account, and a Fixed Deposit to a new branch customer?";
            case 3 -> "Good explanation. Now imagine a walk-in customer at " + bankName
                    + " is upset about a delayed debit card delivery — how would you handle the conversation step by step?";
            default -> "Great, one final question. Why is RBI KYC compliance so critical in banking, and what makes you a strong fit for "
                    + bankName + "?";
        };
    }

    private java.util.List<Map<String, String>> defaultQuestions(String bankName) {
        return java.util.List.of(
                Map.of(
                        "id", "mi1",
                        "category", "Self Introduction",
                        "question", "Tell me about yourself and why you want to build a retail banking career with "
                                + bankName + "."),
                Map.of(
                        "id", "mi2",
                        "category", "Banking Domain",
                        "question",
                        "How would you explain the difference between a Savings Account, Current Account, and Fixed Deposit to a new customer?"),
                Map.of(
                        "id", "mi3",
                        "category", "Customer Handling",
                        "question",
                        "A walk-in customer is upset about a delayed debit card delivery. How will you handle the situation professionally?"));
    }

    public MockInterview evaluateAndRecord(
            String loginId,
            Map<String, String> questionAnswers,
            String recordingUrl,
            String snapshotsJson) {
        CandidateProfile candidate = workflowService.getByLoginId(loginId);
        InterviewEvaluationResult result;

        if ("ollama".equalsIgnoreCase(configuredProvider)) {
            try {
                result = ollamaProvider.evaluate(
                        candidate.getBank().getName(),
                        candidate.getSelfIntroScript(),
                        questionAnswers);
            } catch (Exception e) {
                log.warn("Ollama evaluation unavailable ({}), falling back to Rubric evaluator.", e.getMessage());
                result = rubricProvider.evaluate(
                        candidate.getBank().getName(),
                        candidate.getSelfIntroScript(),
                        questionAnswers);
            }
        } else {
            result = rubricProvider.evaluate(
                    candidate.getBank().getName(),
                    candidate.getSelfIntroScript(),
                    questionAnswers);
        }

        String analysisJson = null;
        try {
            analysisJson = objectMapper.writeValueAsString(Map.of(
                    "strengths", result.strengths(),
                    "improvements", result.improvements(),
                    "questionEvaluations", result.questionEvaluations()));
        } catch (Exception ignored) {}

        return workflowService.submitMockInterview(
                loginId,
                result.communicationScore(),
                result.domainScore(),
                result.confidenceScore(),
                result.feedback(),
                result.evaluationMode(),
                analysisJson,
                recordingUrl,
                snapshotsJson);
    }
}