package com.fic.training.model;

public final class Enums {
    private Enums() {}

    public enum UserRole {
        SUPER_ADMIN,
        ADMIN,
        REVIEWER,
        CANDIDATE
    }

    public enum TrainingStage {
        BANK_PREP,
        ASSESSMENT,
        SELF_INTRO,
        MOCK_INTERVIEW,
        GROOMING,
        NISM,
        COMPLETED
    }

    public enum ReadinessStatus {
        IN_PROGRESS,
        INTERVIEW_READY,
        ON_HOLD
    }

    public enum ReviewStatus {
        PENDING,
        APPROVED,
        REJECTED
    }
}
