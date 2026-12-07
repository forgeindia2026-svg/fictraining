ALTER TABLE training_modules
    ADD COLUMN IF NOT EXISTS demo_question TEXT,
    ADD COLUMN IF NOT EXISTS demo_option_a TEXT,
    ADD COLUMN IF NOT EXISTS demo_option_b TEXT,
    ADD COLUMN IF NOT EXISTS demo_option_c TEXT,
    ADD COLUMN IF NOT EXISTS demo_option_d TEXT,
    ADD COLUMN IF NOT EXISTS demo_correct_index INT;
