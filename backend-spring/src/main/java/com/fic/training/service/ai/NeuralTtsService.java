package com.fic.training.service.ai;

import java.time.Duration;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

@Service
public class NeuralTtsService {

    private final RestClient restClient;
    private final String defaultVoice;

    public NeuralTtsService(
            @Value("${fic.tts.base-url:http://localhost:5050}") String ttsBaseUrl,
            @Value("${fic.tts.voice:en-IN-NeerjaNeural}") String defaultVoice) {
        this.defaultVoice = defaultVoice;
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(4));
        factory.setReadTimeout(Duration.ofSeconds(20));
        this.restClient = RestClient.builder()
                .baseUrl(ttsBaseUrl.replaceAll("/+$", ""))
                .requestFactory(factory)
                .build();
    }

    public byte[] synthesizeMp3(String text) {
        byte[] audio = restClient.post()
                .uri("/speak")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("text", text, "voice", defaultVoice))
                .retrieve()
                .body(byte[].class);
        if (audio == null || audio.length == 0) {
            throw new IllegalStateException("Empty audio returned from Neural TTS service");
        }
        return audio;
    }
}
