package com.fic.training.security;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fic.training.model.Enums.UserRole;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class JwtService {

    private static final String HMAC_ALG = "HmacSHA256";
    private final byte[] secretBytes;
    private final long expirationMinutes;
    private final ObjectMapper objectMapper = new ObjectMapper();

    public JwtService(
            @Value("${fic.jwt.secret}") String secret,
            @Value("${fic.jwt.expiration-minutes:43200}") long expirationMinutes) {
        this.secretBytes = secret.getBytes(StandardCharsets.UTF_8);
        this.expirationMinutes = expirationMinutes;
    }

    public String generateToken(String loginId, UserRole role) {
        try {
            String headerJson = "{\"alg\":\"HS256\",\"typ\":\"JWT\"}";
            long exp = Instant.now().plusSeconds(expirationMinutes * 60).getEpochSecond();
            String payloadJson = objectMapper.writeValueAsString(Map.of(
                    "sub", loginId,
                    "role", role.name(),
                    "exp", exp
            ));
            String header = base64Url(headerJson.getBytes(StandardCharsets.UTF_8));
            String payload = base64Url(payloadJson.getBytes(StandardCharsets.UTF_8));
            String unsigned = header + "." + payload;
            String signature = base64Url(sign(unsigned));
            return unsigned + "." + signature;
        } catch (Exception e) {
            throw new IllegalStateException("Failed to generate JWT", e);
        }
    }

    public Map<String, Object> parseAndValidate(String token) {
        try {
            String[] parts = token.split("\\.");
            if (parts.length != 3) {
                throw new IllegalArgumentException("Malformed JWT");
            }
            String unsigned = parts[0] + "." + parts[1];
            String expectedSig = base64Url(sign(unsigned));
            if (!expectedSig.equals(parts[2])) {
                throw new IllegalArgumentException("Invalid JWT signature");
            }
            byte[] decodedPayload = Base64.getUrlDecoder().decode(parts[1]);
            Map<String, Object> claims = objectMapper.readValue(
                    decodedPayload, new TypeReference<>() {});
            long exp = ((Number) claims.get("exp")).longValue();
            if (Instant.now().getEpochSecond() > exp) {
                throw new IllegalArgumentException("JWT expired");
            }
            return claims;
        } catch (Exception e) {
            throw new IllegalArgumentException("Invalid JWT token", e);
        }
    }

    private byte[] sign(String data) throws Exception {
        Mac mac = Mac.getInstance(HMAC_ALG);
        mac.init(new SecretKeySpec(secretBytes, HMAC_ALG));
        return mac.doFinal(data.getBytes(StandardCharsets.UTF_8));
    }

    private static String base64Url(byte[] bytes) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }
}
