-- Allow every lesson module to store BOTH a video (s3_key) AND an attached real PDF study guide (pdf_s3_key)
ALTER TABLE training_modules
    ADD COLUMN IF NOT EXISTS pdf_s3_key VARCHAR(500);

UPDATE training_modules
SET pdf_s3_key = s3_key
WHERE UPPER(content_type) = 'PDF'
  AND pdf_s3_key IS NULL
  AND s3_key IS NOT NULL;
