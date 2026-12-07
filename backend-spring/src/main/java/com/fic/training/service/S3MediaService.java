package com.fic.training.service;

import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class S3MediaService {

    private final String bucket;
    private final String region;

    public S3MediaService(
            @Value("${fic.s3.bucket}") String bucket,
            @Value("${fic.s3.region}") String region) {
        this.bucket = bucket;
        this.region = region;
    }

    /**
     * Generates an S3 object key and presigned PUT URL payload.
     * Wire AWS SDK v2 S3Presigner here when deploying with IAM credentials.
     */
    public Map<String, String> createPresignedUpload(String category, String candidateLoginId, String fileName) {
        String safeFile = fileName.replaceAll("[^a-zA-Z0-9._-]", "_");
        String s3Key = String.format("candidates/%s/%s/%s-%s",
                candidateLoginId, category.toLowerCase(), UUID.randomUUID().toString().substring(0, 8), safeFile);
        String uploadUrl = String.format("https://%s.s3.%s.amazonaws.com/%s?X-Amz-Expires=600",
                bucket, region, s3Key);
        return Map.of(
                "s3Key", s3Key,
                "uploadUrl", uploadUrl,
                "bucket", bucket
        );
    }
}
