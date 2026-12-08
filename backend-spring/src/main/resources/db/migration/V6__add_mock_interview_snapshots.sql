ALTER TABLE mock_interviews
    ADD COLUMN IF NOT EXISTS snapshots_json TEXT;
