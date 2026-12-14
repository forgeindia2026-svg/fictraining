ALTER TABLE candidate_profiles
    ADD COLUMN IF NOT EXISTS watched_module_ids TEXT,
    ADD COLUMN IF NOT EXISTS completed_nism_module_ids TEXT,
    ADD COLUMN IF NOT EXISTS checked_grooming_items TEXT;
