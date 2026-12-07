package com.fic.training.service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CloudinaryStorageService {

    private static final Logger log = LoggerFactory.getLogger(CloudinaryStorageService.class);

    private final String cloudName;
    private final String apiKey;
    private final String apiSecret;
    private final RestClient restClient;

    public CloudinaryStorageService(
            @Value("${fic.cloudinary.cloud-name:}") String cloudName,
            @Value("${fic.cloudinary.api-key:}") String apiKey,
            @Value("${fic.cloudinary.api-secret:}") String apiSecret) {
        this.cloudName = cloudName == null ? "" : cloudName.trim();
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.apiSecret = apiSecret == null ? "" : apiSecret.trim();

        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(10));
        factory.setReadTimeout(Duration.ofSeconds(120));
        this.restClient = RestClient.builder().requestFactory(factory).build();
    }

    public boolean isConfigured() {
        return !cloudName.isEmpty() && !apiKey.isEmpty() && !apiSecret.isEmpty();
    }

    /**
     * Uploads a video, PDF, or image directly to Cloudinary using signed upload API.
     * Returns the permanent HTTPS secure_url on Cloudinary CDN.
     */
    public String uploadFile(MultipartFile file, String folder, String contentTypeHint) {
        if (!isConfigured()) {
            throw new IllegalStateException("Cloudinary credentials are not configured");
        }
        try {
            String resourceType = resolveResourceType(file, contentTypeHint);
            long timestamp = Instant.now().getEpochSecond();
            String cleanFolder = folder.replaceAll("^/+|/+$", "");
            String toSign = "folder=" + cleanFolder + "&timestamp=" + timestamp + apiSecret;
            String signature = sha1Hex(toSign);

            byte[] bytes = file.getBytes();
            String filename = file.getOriginalFilename() == null ? "upload.bin" : file.getOriginalFilename();
            ByteArrayResource fileResource = new ByteArrayResource(bytes) {
                @Override
                public String getFilename() {
                    return filename;
                }
            };

            MultiValueMap<String, Object> body = new LinkedMultiValueMap<>();
            body.add("file", fileResource);
            body.add("api_key", apiKey);
            body.add("timestamp", String.valueOf(timestamp));
            body.add("folder", cleanFolder);
            body.add("signature", signature);

            String url = "https://api.cloudinary.com/v1_1/" + cloudName + "/" + resourceType + "/upload";

            @SuppressWarnings("unchecked")
            Map<String, Object> response = restClient.post()
                    .uri(url)
                    .contentType(MediaType.MULTIPART_FORM_DATA)
                    .body(body)
                    .retrieve()
                    .body(Map.class);

            if (response == null || response.get("secure_url") == null) {
                throw new IllegalStateException("Cloudinary did not return secure_url");
            }
            String secureUrl = response.get("secure_url").toString();
            log.info("Uploaded {} to Cloudinary ({}): {}", filename, resourceType, secureUrl);
            return secureUrl;
        } catch (Exception e) {
            throw new IllegalStateException("Cloudinary upload failed: " + e.getMessage(), e);
        }
    }

    private String resolveResourceType(MultipartFile file, String hint) {
        String h = hint == null ? "" : hint.toUpperCase();
        String name = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase();
        if (h.contains("VIDEO") || name.endsWith(".mp4") || name.endsWith(".webm") || name.endsWith(".mov")) {
            return "video";
        }
        if (h.contains("PDF") || name.endsWith(".pdf")) {
            return "raw";
        }
        return "auto";
    }

    private static String sha1Hex(String input) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-1");
        byte[] digest = md.digest(input.getBytes(StandardCharsets.UTF_8));
        StringBuilder sb = new StringBuilder();
        for (byte b : digest) {
            sb.append(String.format("%02x", b));
        }
        return sb.toString();
    }
}
