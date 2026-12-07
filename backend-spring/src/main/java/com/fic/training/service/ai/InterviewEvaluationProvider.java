package com.fic.training.service.ai;

import java.util.Map;

public interface InterviewEvaluationProvider {
    InterviewEvaluationResult evaluate(
            String bankName,
            String selfIntroScript,
            Map<String, String> questionAnswers);
}
