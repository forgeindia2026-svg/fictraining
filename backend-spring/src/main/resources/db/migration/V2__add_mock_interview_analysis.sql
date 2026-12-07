-- V2: Store full structured question-by-question AI interview analysis JSON
ALTER TABLE mock_interviews
    ADD COLUMN IF NOT EXISTS analysis_json TEXT;
