-- Add optional custom or auto-extracted video thumbnail URL/key to training_modules
ALTER TABLE training_modules
    ADD COLUMN IF NOT EXISTS thumbnail_s3_key VARCHAR(500);
