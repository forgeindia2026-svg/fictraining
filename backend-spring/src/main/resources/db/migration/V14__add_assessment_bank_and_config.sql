ALTER TABLE banks
    ADD COLUMN IF NOT EXISTS assessment_question_count INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS assessment_timer_minutes INT NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS assessment_questions (
    id UUID PRIMARY KEY,
    bank_id UUID NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
    question_text TEXT NOT NULL,
    option_a TEXT NOT NULL,
    option_b TEXT NOT NULL,
    option_c TEXT,
    option_d TEXT,
    correct_index INT NOT NULL DEFAULT 0,
    sequence_order INT NOT NULL DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_assessment_questions_bank_order
    ON assessment_questions(bank_id, sequence_order);
