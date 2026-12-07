-- FIC Banking Training App — PostgreSQL Initial Schema (V1)

CREATE TABLE users (
    id              UUID PRIMARY KEY,
    login_id        VARCHAR(64) NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    full_name       VARCHAR(150) NOT NULL,
    email           VARCHAR(150),
    phone           VARCHAR(30),
    role            VARCHAR(32) NOT NULL,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE banks (
    id              UUID PRIMARY KEY,
    name            VARCHAR(120) NOT NULL UNIQUE,
    code            VARCHAR(24) NOT NULL UNIQUE,
    role_title      VARCHAR(160) NOT NULL,
    description     TEXT,
    logo_s3_key     VARCHAR(255),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE candidate_profiles (
    id                  UUID PRIMARY KEY,
    user_id             UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    bank_id             UUID NOT NULL REFERENCES banks(id),
    current_stage       VARCHAR(32) NOT NULL DEFAULT 'BANK_PREP',
    readiness_status    VARCHAR(32) NOT NULL DEFAULT 'IN_PROGRESS',
    bank_prep_completed BOOLEAN NOT NULL DEFAULT FALSE,
    self_intro_script   TEXT,
    overall_score       NUMERIC(5,2),
    interview_ready_at  TIMESTAMP WITH TIME ZONE,
    created_at          TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE training_modules (
    id              UUID PRIMARY KEY,
    bank_id         UUID NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
    category        VARCHAR(32) NOT NULL,
    day_number      INT NOT NULL DEFAULT 1,
    title           VARCHAR(200) NOT NULL,
    content_type    VARCHAR(32) NOT NULL DEFAULT 'PDF',
    s3_key          VARCHAR(255),
    sequence_order  INT NOT NULL DEFAULT 1
);

CREATE TABLE assessment_attempts (
    id              UUID PRIMARY KEY,
    candidate_id    UUID NOT NULL REFERENCES candidate_profiles(id) ON DELETE CASCADE,
    attempt_number  INT NOT NULL,
    correct_answers INT NOT NULL,
    total_questions INT NOT NULL,
    score_percent   NUMERIC(5,2) NOT NULL,
    passed          BOOLEAN NOT NULL,
    submitted_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE mock_interviews (
    id                  UUID PRIMARY KEY,
    candidate_id        UUID NOT NULL REFERENCES candidate_profiles(id) ON DELETE CASCADE,
    evaluation_mode     VARCHAR(32) NOT NULL DEFAULT 'RUBRIC',
    communication_score NUMERIC(5,2) NOT NULL,
    domain_score        NUMERIC(5,2) NOT NULL,
    confidence_score    NUMERIC(5,2) NOT NULL,
    overall_score       NUMERIC(5,2) NOT NULL,
    passed              BOOLEAN NOT NULL,
    feedback            TEXT,
    completed_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE grooming_submissions (
    id               UUID PRIMARY KEY,
    candidate_id     UUID NOT NULL REFERENCES candidate_profiles(id) ON DELETE CASCADE,
    video_s3_key     VARCHAR(255) NOT NULL,
    review_status    VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    score            NUMERIC(5,2),
    reviewer_remarks TEXT,
    submitted_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reviewed_at      TIMESTAMP WITH TIME ZONE
);

CREATE TABLE nism_submissions (
    id                  UUID PRIMARY KEY,
    candidate_id        UUID NOT NULL REFERENCES candidate_profiles(id) ON DELETE CASCADE,
    screenshot_s3_key   VARCHAR(255) NOT NULL,
    certificate_no      VARCHAR(100),
    claimed_score       NUMERIC(5,2),
    verified_score      NUMERIC(5,2),
    verification_status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    reviewer_remarks    TEXT,
    submitted_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    verified_at         TIMESTAMP WITH TIME ZONE
);

CREATE TABLE certificates (
    id               UUID PRIMARY KEY,
    candidate_id     UUID NOT NULL UNIQUE REFERENCES candidate_profiles(id) ON DELETE CASCADE,
    certificate_code VARCHAR(64) NOT NULL UNIQUE,
    pdf_s3_key       VARCHAR(255) NOT NULL,
    final_score      NUMERIC(5,2) NOT NULL,
    issued_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_candidate_bank ON candidate_profiles(bank_id);
CREATE INDEX idx_candidate_stage ON candidate_profiles(current_stage);
CREATE INDEX idx_grooming_status ON grooming_submissions(review_status);
CREATE INDEX idx_nism_status ON nism_submissions(verification_status);
