package com.fic.training.service.ai;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Duration;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

@Component
public class OllamaInterviewEvaluationProvider implements InterviewEvaluationProvider {

    private static final Logger log = LoggerFactory.getLogger(OllamaInterviewEvaluationProvider.class);

    private final RestClient restClient;
    private final String ollamaBaseUrl;
    private final String ollamaModel;
    private final ObjectMapper objectMapper;

    public OllamaInterviewEvaluationProvider(
            @Value("${fic.ai.ollama-base-url:http://localhost:11434}") String ollamaBaseUrl,
            @Value("${fic.ai.ollama-model:llama3.2:1b}") String ollamaModel,
            ObjectMapper objectMapper) {
        this.ollamaBaseUrl = ollamaBaseUrl.replaceAll("/+$", "");
        this.ollamaModel = ollamaModel;
        this.objectMapper = objectMapper;

        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(4));
        factory.setReadTimeout(Duration.ofSeconds(90));
        this.restClient = RestClient.builder()
                .baseUrl(this.ollamaBaseUrl)
                .requestFactory(factory)
                .build();
    }

    public String getModel() {
        return ollamaModel;
    }

    public String getBaseUrl() {
        return ollamaBaseUrl;
    }

    public boolean isHealthy() {
        try {
            restClient.get().uri("/api/tags").retrieve().toBodilessEntity();
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public java.util.List<Map<String, String>> generateQuestions(String bankName, String selfIntroScript) {
        String prompt = """
                You are a senior Retail Banking HR Interviewer for %s.
                Generate 3 concise, practical spoken interview questions for a fresher banking candidate.
                Candidate Self Intro: %s

                Return ONLY a valid JSON object in this exact format:
                {
                  "questions": [
                    {"id": "ai-q1", "category": "Self Introduction & Motivation", "question": "..."},
                    {"id": "ai-q2", "category": "Banking Products & KYC", "question": "..."},
                    {"id": "ai-q3", "category": "Customer Handling & Sales", "question": "..."}
                  ]
                }
                """.formatted(
                bankName,
                selfIntroScript == null || selfIntroScript.isBlank() ? "(Not provided)" : selfIntroScript);

        Map<String, Object> requestBody = Map.of(
                "model", ollamaModel,
                "prompt", prompt,
                "stream", false,
                "format", "json",
                "options", Map.of("temperature", 0.5));

        @SuppressWarnings("unchecked")
        Map<String, Object> ollamaResponse = restClient.post()
                .uri("/api/generate")
                .contentType(MediaType.APPLICATION_JSON)
                .body(requestBody)
                .retrieve()
                .body(Map.class);

        if (ollamaResponse == null || ollamaResponse.get("response") == null) {
            throw new IllegalStateException("Empty question response from Ollama");
        }

        String rawJson = ollamaResponse.get("response").toString().trim();
        try {
            Map<String, Object> parsed = objectMapper.readValue(rawJson, new TypeReference<>() {});
            @SuppressWarnings("unchecked")
            java.util.List<Map<String, Object>> rawList =
                    (java.util.List<Map<String, Object>>) parsed.get("questions");
            if (rawList == null || rawList.isEmpty()) {
                throw new IllegalStateException("No questions returned");
            }
            java.util.List<Map<String, String>> result = new java.util.ArrayList<>();
            int idx = 1;
            for (Map<String, Object> item : rawList) {
                String qText = String.valueOf(item.getOrDefault("question", "")).trim();
                if (qText.isEmpty()) continue;
                result.add(Map.of(
                        "id", String.valueOf(item.getOrDefault("id", "ai-q" + idx)),
                        "category", String.valueOf(item.getOrDefault("category", "Banking Interview")),
                        "question", qText));
                idx++;
                if (result.size() == 3) break;
            }
            if (result.isEmpty()) {
                throw new IllegalStateException("Parsed question list empty");
            }
            return result;
        } catch (Exception e) {
            throw new IllegalStateException("Failed to parse Ollama questions JSON: " + rawJson, e);
        }
    }

    public String generateNextConversationalTurn(
            String bankName,
            String candidateName,
            String selfIntroScript,
            java.util.List<Map<String, String>> history,
            int turnNumber,
            int maxTurns) {
        StringBuilder transcript = new StringBuilder();
        for (Map<String, String> msg : history) {
            String role = "ai".equalsIgnoreCase(msg.getOrDefault("role", "")) ? "Interviewer" : "Candidate";
            transcript.append(role).append(": ").append(msg.getOrDefault("text", "")).append("\n");
        }

        String stageInstruction = switch (turnNumber) {
            case 1 -> "Greet " + candidateName + " warmly by first name for their " + bankName
                    + " retail banking interview and ask an engaging opening question about their background and motivation for banking.";
            case 2 -> "Briefly acknowledge what the candidate just said in 1 short sentence, then ask a natural follow-up question probing their knowledge of retail banking products (Savings, Current, FD, or KYC/CASA).";
            case 3 -> "Briefly react to their answer in 1 short sentence, then present a realistic branch customer-handling or ethical cross-selling scenario at "
                    + bankName + " and ask how they would handle it.";
            default -> "Briefly acknowledge their response in 1 short sentence, then ask a crisp final question ("
                    + turnNumber + " of " + maxTurns
                    + ") about compliance, teamwork, or why they should be selected for " + bankName + ".";
        };

        String prompt = """
                You are Priya, a professional, friendly senior Retail Banking HR Interviewer at %s conducting a live spoken video interview.
                Candidate Name: %s
                Candidate Self Intro (context): %s

                Conversation so far:
                %s

                Task for Turn %d of %d:
                %s

                Rules:
                - Speak naturally as in a real voice video call (maximum 2-3 short sentences total).
                - Ask ONLY ONE clear question.
                - Do not include markdown, bullet points, or stage directions.
                - Return ONLY a valid JSON object: {"reply": "<your spoken words>"}
                """.formatted(
                bankName,
                candidateName,
                selfIntroScript == null || selfIntroScript.isBlank() ? "(Not provided)" : selfIntroScript,
                transcript.isEmpty() ? "(Interview just started)" : transcript.toString(),
                turnNumber,
                maxTurns,
                stageInstruction);

        Map<String, Object> requestBody = Map.of(
                "model", ollamaModel,
                "prompt", prompt,
                "stream", false,
                "format", "json",
                "options", Map.of("temperature", 0.55));

        @SuppressWarnings("unchecked")
        Map<String, Object> ollamaResponse = restClient.post()
                .uri("/api/generate")
                .contentType(MediaType.APPLICATION_JSON)
                .body(requestBody)
                .retrieve()
                .body(Map.class);

        if (ollamaResponse == null || ollamaResponse.get("response") == null) {
            throw new IllegalStateException("Empty turn response from Ollama");
        }

        String rawJson = ollamaResponse.get("response").toString().trim();
        try {
            Map<String, Object> parsed = objectMapper.readValue(rawJson, new TypeReference<>() {});
            String reply = String.valueOf(parsed.getOrDefault("reply", "")).trim();
            if (reply.isEmpty()) {
                throw new IllegalStateException("Blank reply from Ollama");
            }
            return reply;
        } catch (Exception e) {
            throw new IllegalStateException("Failed to parse Ollama turn JSON: " + rawJson, e);
        }
    }

    @Override
    public InterviewEvaluationResult evaluate(
            String bankName,
            String selfIntroScript,
            Map<String, String> questionAnswers) {
        StringBuilder qaBlock = new StringBuilder();
        int qNum = 1;
        for (Map.Entry<String, String> entry : questionAnswers.entrySet()) {
            qaBlock.append("Q").append(qNum++).append(": ").append(entry.getKey()).append("\n")
                    .append("Candidate Answer: ").append(entry.getValue()).append("\n\n");
        }

        String prompt = """
                You are a STRICT senior Retail Banking HR Panelist for %s.
                Grade the candidate honestly based ONLY on what they actually said.
                STRICT SCORING RULES:
                - 0 to 25: Empty, "no voice response", "I don't know", or completely off-topic.
                - 26 to 50: Very short (<12 words) or vague without banking specifics.
                - 51 to 69: Partially correct but lacks depth, examples, or compliance/customer empathy.
                - 70 to 84: Solid, clear, accurate retail banking answer.
                - 85 to 95: Exceptional, structured banking answer with clear examples.
                NEVER inflate scores for weak or short answers.

                Candidate Self Introduction:
                %s

                Interview Transcript:
                %s

                Return ONLY a valid JSON object with these exact keys:
                {
                  "communicationScore": <0-100>,
                  "domainScore": <0-100>,
                  "confidenceScore": <0-100>,
                  "feedback": "<2-3 honest sentences summarizing performance>",
                  "strengths": ["<specific strength 1>", "<specific strength 2>"],
                  "improvements": ["<specific gap 1>", "<specific gap 2>"],
                  "questionEvaluations": [
                    {"question": "<Q1 text>", "score": <0-100>, "critique": "<1 concise honest sentence about their actual answer>"}
                  ]
                }
                """.formatted(
                bankName,
                selfIntroScript == null || selfIntroScript.isBlank() ? "(Not provided)" : selfIntroScript,
                qaBlock.toString());

        Map<String, Object> requestBody = Map.of(
                "model", ollamaModel,
                "prompt", prompt,
                "stream", false,
                "format", "json",
                "options", Map.of("temperature", 0.15));

        @SuppressWarnings("unchecked")
        Map<String, Object> ollamaResponse = restClient.post()
                .uri("/api/generate")
                .contentType(MediaType.APPLICATION_JSON)
                .body(requestBody)
                .retrieve()
                .body(Map.class);

        if (ollamaResponse == null || ollamaResponse.get("response") == null) {
            throw new IllegalStateException("Empty response from Ollama");
        }

        String rawJson = ollamaResponse.get("response").toString().trim();
        try {
            Map<String, Object> parsed = objectMapper.readValue(rawJson, new TypeReference<>() {});

            // Evidence-based anti-inflation calibration from actual candidate words
            java.util.List<Double> evidenceScores = questionAnswers.values().stream()
                    .map(RubricInterviewEvaluationProvider::scoreSingleAnswer)
                    .toList();
            double evidenceAvg = evidenceScores.stream().mapToDouble(Double::doubleValue).average().orElse(20.0);
            // Allow Ollama +/- 14 points around evidence ceiling so weak answers can never inflate to 85%
            double maxAllowed = Math.min(96.0, evidenceAvg + 14.0);

            double comm = round1(Math.min(maxAllowed, clampScore(parsed.get("communicationScore"), evidenceAvg)));
            double domain = round1(Math.min(maxAllowed, clampScore(parsed.get("domainScore"), evidenceAvg)));
            double conf = round1(Math.min(maxAllowed, clampScore(parsed.get("confidenceScore"), evidenceAvg)));

            String feedback = String.valueOf(parsed.getOrDefault(
                    "feedback",
                    "Evaluated by Ollama AI based on your spoken banking interview responses."));

            java.util.List<String> strengths = extractStringList(parsed.get("strengths"),
                    evidenceAvg >= 65
                            ? java.util.List.of("Clear spoken communication during the live video interview.")
                            : java.util.List.of("Completed the mock interview call."));
            java.util.List<String> improvements = extractStringList(parsed.get("improvements"),
                    evidenceAvg < 65
                            ? java.util.List.of("Give longer, detailed answers using specific retail banking concepts.")
                            : java.util.List.of("Include more concrete customer and product examples."));

            @SuppressWarnings("unchecked")
            java.util.List<Map<String, Object>> rawQEvals =
                    (java.util.List<Map<String, Object>>) parsed.get("questionEvaluations");

            java.util.List<InterviewEvaluationResult.QuestionEvaluation> qEvals = new java.util.ArrayList<>();
            int idx = 0;
            for (Map.Entry<String, String> entry : questionAnswers.entrySet()) {
                double evScore = evidenceScores.get(idx);
                double evCap = Math.min(95.0, evScore + 14.0);
                double llmQScore = evScore;
                String critique = evScore < 45
                        ? "Answer was too brief or missing key banking details."
                        : "Relevant answer; consider adding specific banking product or KYC examples.";

                if (rawQEvals != null && idx < rawQEvals.size()) {
                    Map<String, Object> rq = rawQEvals.get(idx);
                    llmQScore = Math.min(evCap, clampScore(rq.get("score"), evScore));
                    String c = String.valueOf(rq.getOrDefault("critique", "")).trim();
                    if (!c.isEmpty()) critique = c;
                }
                qEvals.add(new InterviewEvaluationResult.QuestionEvaluation(
                        entry.getKey(),
                        entry.getValue(),
                        round1(llmQScore),
                        critique));
                idx++;
            }

            log.info("Ollama ({}) strictly evaluated interview for {}: comm={}, domain={}, conf={}, evidenceAvg={}",
                    ollamaModel, bankName, comm, domain, conf, round1(evidenceAvg));
            return new InterviewEvaluationResult(
                    comm,
                    domain,
                    conf,
                    feedback,
                    "OLLAMA:" + ollamaModel + " (Strict)",
                    strengths,
                    improvements,
                    qEvals);
        } catch (Exception e) {
            throw new IllegalStateException("Failed to parse Ollama JSON response: " + rawJson, e);
        }
    }

    private static java.util.List<String> extractStringList(Object raw, java.util.List<String> fallback) {
        if (raw instanceof java.util.List<?> list) {
            java.util.List<String> out = new java.util.ArrayList<>();
            for (Object item : list) {
                if (item != null && !item.toString().trim().isEmpty()) {
                    out.add(item.toString().trim());
                }
            }
            if (!out.isEmpty()) return out;
        }
        return fallback;
    }

    private static double round1(double val) {
        return Math.round(val * 10.0) / 10.0;
    }

    private static double clampScore(Object val, double fallback) {
        if (val instanceof Number n) {
            return Math.max(0.0, Math.min(100.0, n.doubleValue()));
        }
        try {
            if (val != null) {
                return Math.max(0.0, Math.min(100.0, Double.parseDouble(val.toString())));
            }
        } catch (NumberFormatException ignored) {}
        return fallback;
    }
}
