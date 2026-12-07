package com.fic.training.service.ai;

import com.fic.training.service.ai.InterviewEvaluationResult.QuestionEvaluation;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Component;

@Component
public class RubricInterviewEvaluationProvider implements InterviewEvaluationProvider {

    private static final List<String> BANKING_KEYWORDS = List.of(
            "banking", "customer", "hdfc", "icici", "axis", "kyc", "casa",
            "savings", "current", "deposit", "interest", "loan", "compliance",
            "listen", "apologize", "verify", "resolve", "follow", "growth", "finance",
            "account", "branch", "pan", "aadhaar", "rbi", "service", "debit", "card");

    @Override
    public InterviewEvaluationResult evaluate(
            String bankName,
            String selfIntroScript,
            Map<String, String> questionAnswers) {
        List<QuestionEvaluation> perQuestion = new ArrayList<>();
        double totalScore = 0;
        int validAnswered = 0;

        for (Map.Entry<String, String> entry : questionAnswers.entrySet()) {
            String q = entry.getKey();
            String a = entry.getValue() == null ? "" : entry.getValue().trim();
            double qScore = scoreSingleAnswer(a);
            if (qScore >= 40) validAnswered++;
            totalScore += qScore;
            perQuestion.add(new QuestionEvaluation(q, a, round1(qScore), critiqueSingleAnswer(a, qScore)));
        }

        double avg = questionAnswers.isEmpty() ? 0.0 : totalScore / questionAnswers.size();
        double commScore = round1(clamp(avg + 2.0, 10.0, 94.0));
        double domainScore = round1(clamp(avg - 2.0, 10.0, 95.0));
        double confidenceScore = round1(clamp(avg, 10.0, 94.0));

        List<String> strengths = new ArrayList<>();
        List<String> improvements = new ArrayList<>();
        if (validAnswered == questionAnswers.size() && avg >= 70.0) {
            strengths.add("Answered all " + questionAnswers.size() + " banking interview questions with clear substance.");
            strengths.add("Demonstrated relevant retail banking vocabulary and customer focus for " + bankName + ".");
        } else if (validAnswered > 0) {
            strengths.add("Attempted " + validAnswered + " of " + questionAnswers.size() + " questions.");
        } else {
            strengths.add("Completed the interview session structure.");
        }

        if (avg < 65.0) {
            improvements.add("Provide complete, 2-3 sentence spoken answers instead of brief or incomplete replies.");
            improvements.add("Include specific banking terms (KYC OVDs, Savings vs Current vs FD, empathetic resolution steps).");
        } else {
            improvements.add("Add concrete real-life or branch examples to push domain depth above 90%.");
        }

        String feedback = avg >= 65.0
                ? "Solid performance for " + bankName + " with clear banking fundamentals across your spoken responses."
                : "Responses were too brief or lacked key retail banking concepts for " + bankName
                        + ". Review the per-question critique below and retry.";

        return new InterviewEvaluationResult(
                commScore,
                domainScore,
                confidenceScore,
                feedback,
                "RUBRIC_STRICT",
                strengths,
                improvements,
                perQuestion);
    }

    public static double scoreSingleAnswer(String answer) {
        if (answer == null) return 10.0;
        String lower = answer.trim().toLowerCase();
        if (lower.isEmpty()
                || lower.contains("no voice response")
                || lower.equals("i don't know")
                || lower.equals("dont know")
                || lower.equals("no idea")
                || lower.equals("skip")) {
            return 15.0;
        }
        String[] words = lower.split("\\s+");
        int wordCount = words.length;
        if (wordCount < 5) {
            return 22.0;
        }
        long hits = BANKING_KEYWORDS.stream().filter(lower::contains).count();
        if (wordCount < 12) {
            return clamp(32.0 + hits * 6.0, 28.0, 56.0);
        }
        double lengthComponent = Math.min(wordCount, 45) / 45.0 * 42.0;
        double domainComponent = Math.min(hits, 5) / 5.0 * 38.0;
        return clamp(18.0 + lengthComponent + domainComponent, 25.0, 94.0);
    }

    private static String critiqueSingleAnswer(String answer, double score) {
        if (score <= 25.0) {
            return "No meaningful banking answer captured. Speak a full, structured 2-3 sentence response.";
        }
        if (score < 55.0) {
            return "Too brief or vague. Elaborate with specific banking concepts, customer steps, or examples.";
        }
        if (score < 75.0) {
            return "Good start, but can be strengthened with sharper banking terminology (KYC, CASA, TAT, suitability).";
        }
        return "Clear, structured, and relevant retail banking response with good customer focus.";
    }

    private static double clamp(double val, double min, double max) {
        return Math.max(min, Math.min(max, val));
    }

    private static double round1(double val) {
        return Math.round(val * 10.0) / 10.0;
    }
}
