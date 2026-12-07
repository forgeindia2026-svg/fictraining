package com.fic.training.service;

import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Service;

@Service
public class LiveInterviewMonitorService {

    public record LiveSession(
            String loginId,
            String candidateName,
            String bankName,
            int currentTurn,
            int maxTurns,
            String currentQuestion,
            String phase,
            int elapsedSeconds,
            boolean recordingVideo,
            String snapshotBase64,
            Instant updatedAt) {}

    private final Map<String, LiveSession> activeSessions = new ConcurrentHashMap<>();

    public void updateSession(
            String loginId,
            String candidateName,
            String bankName,
            int currentTurn,
            int maxTurns,
            String currentQuestion,
            String phase,
            int elapsedSeconds,
            boolean recordingVideo,
            String snapshotBase64) {
        LiveSession existing = activeSessions.get(loginId);
        String resolvedSnapshot = (snapshotBase64 != null && !snapshotBase64.isBlank())
                ? snapshotBase64
                : (existing != null ? existing.snapshotBase64() : null);

        activeSessions.put(
                loginId,
                new LiveSession(
                        loginId,
                        candidateName,
                        bankName,
                        currentTurn,
                        maxTurns,
                        currentQuestion == null ? "" : currentQuestion,
                        phase == null ? "LIVE" : phase,
                        Math.max(0, elapsedSeconds),
                        recordingVideo,
                        resolvedSnapshot,
                        Instant.now()));
    }

    public void removeSession(String loginId) {
        activeSessions.remove(loginId);
    }

    public List<LiveSession> listActiveSessions() {
        Instant cutoff = Instant.now().minusSeconds(25);
        activeSessions.entrySet().removeIf(e -> e.getValue().updatedAt().isBefore(cutoff));
        return activeSessions.values().stream()
                .sorted(Comparator.comparing(LiveSession::updatedAt).reversed())
                .toList();
    }
}
