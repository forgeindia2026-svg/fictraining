ALTER TABLE candidate_profiles
    ADD COLUMN IF NOT EXISTS completed_module_ids TEXT;
