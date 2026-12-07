package com.fic.training.service.ai;

import java.util.List;

public record InterviewEvaluationResult(
        double communicationScore,
        double domainScore,
        double confidenceScore,
        String feedback,
        String evaluationMode,
        List<String> strengths,
        List<String> improvements,
        List<QuestionEvaluation> questionEvaluations) {

    public record QuestionEvaluation(
            String question,
            String candidateAnswer,
            double score,
            String critique) {}
}
