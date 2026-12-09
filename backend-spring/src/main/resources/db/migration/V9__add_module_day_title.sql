-- Add Admin-defined custom day_title to training_modules for unlimited custom-named training days
ALTER TABLE training_modules
    ADD COLUMN IF NOT EXISTS day_title VARCHAR(120);
