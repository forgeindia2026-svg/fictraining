ALTER TABLE training_modules
    ADD COLUMN IF NOT EXISTS demo_questions_json TEXT;
