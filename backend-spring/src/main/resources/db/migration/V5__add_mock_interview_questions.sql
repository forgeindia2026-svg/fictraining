CREATE TABLE IF NOT EXISTS mock_interview_questions (
    id UUID PRIMARY KEY,
    bank_id UUID NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
    category VARCHAR(64) NOT NULL DEFAULT 'Banking & HR',
    question_text TEXT NOT NULL,
    sequence_order INT NOT NULL DEFAULT 1,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_mock_questions_bank
    ON mock_interview_questions (bank_id, sequence_order, created_at);
