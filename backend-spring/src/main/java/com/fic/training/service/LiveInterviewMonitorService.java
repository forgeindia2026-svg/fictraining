package com.fic.training.service;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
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

    public record SnapshotFrame(
            int sec,
            int turn,
            String dataUrl) {}

    public static class WebRtcSignalBox {
        public String watchSessionId;
        public String offerSdp;
        public String offerType;
        public String answerSdp;
        public String answerType;
        public final List<Map<String, Object>> adminIce = new ArrayList<>();
        public final List<Map<String, Object>> candidateIce = new ArrayList<>();
        public Instant updatedAt = Instant.now();
    }

    private static final int MAX_STORED_FRAMES = 45;

    private final Map<String, LiveSession> activeSessions = new ConcurrentHashMap<>();
    private final Map<String, List<SnapshotFrame>> sessionSnapshots = new ConcurrentHashMap<>();
    private final Map<String, WebRtcSignalBox> signalBoxes = new ConcurrentHashMap<>();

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
        String key = normalize(loginId);
        LiveSession existing = activeSessions.get(key);
        String resolvedSnapshot = (snapshotBase64 != null && !snapshotBase64.isBlank())
                ? snapshotBase64
                : (existing != null ? existing.snapshotBase64() : null);

        if (snapshotBase64 != null && !snapshotBase64.isBlank()) {
            String dataUrl = toDataUrl(snapshotBase64.trim());
            List<SnapshotFrame> frames = sessionSnapshots.computeIfAbsent(key, k -> new ArrayList<>());
            synchronized (frames) {
                if (frames.size() >= MAX_STORED_FRAMES) {
                    // Thin alternating frames evenly to stay compact while preserving start..end
                    for (int i = frames.size() - 2; i >= 1; i -= 2) {
                        frames.remove(i);
                        if (frames.size() < MAX_STORED_FRAMES) break;
                    }
                }
                frames.add(new SnapshotFrame(Math.max(0, elapsedSeconds), currentTurn, dataUrl));
            }
        }

        activeSessions.put(
                key,
                new LiveSession(
                        key,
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

    public List<SnapshotFrame> consumeSnapshots(String loginId) {
        List<SnapshotFrame> removed = sessionSnapshots.remove(normalize(loginId));
        return removed == null ? List.of() : List.copyOf(removed);
    }

    public void removeSession(String loginId) {
        String key = normalize(loginId);
        activeSessions.remove(key);
        sessionSnapshots.remove(key);
        signalBoxes.remove(key);
    }

    public List<LiveSession> listActiveSessions() {
        Instant cutoff = Instant.now().minusSeconds(25);
        activeSessions.entrySet().removeIf(e -> e.getValue().updatedAt().isBefore(cutoff));
        return activeSessions.values().stream()
                .sorted(Comparator.comparing(LiveSession::updatedAt).reversed())
                .toList();
    }

    private String toDataUrl(String raw) {
        if (raw.startsWith("data:image/")) return raw;
        if (raw.startsWith("iVBOR")) return "data:image/png;base64," + raw;
        return "data:image/jpeg;base64," + raw;
    }

    // --- WebRTC Signaling (Admin <-> Candidate) ---

    public synchronized void setAdminOffer(
            String loginId,
            String watchSessionId,
            String sdp,
            String type,
            List<Map<String, Object>> iceCandidates) {
        String key = normalize(loginId);
        WebRtcSignalBox box = new WebRtcSignalBox();
        box.watchSessionId = watchSessionId;
        box.offerSdp = sdp;
        box.offerType = type == null ? "offer" : type;
        if (iceCandidates != null) {
            box.adminIce.addAll(iceCandidates);
        }
        box.updatedAt = Instant.now();
        signalBoxes.put(key, box);
    }

    public synchronized void addAdminIce(
            String loginId, String watchSessionId, Map<String, Object> candidate) {
        WebRtcSignalBox box = signalBoxes.get(normalize(loginId));
        if (box != null && watchSessionId != null && watchSessionId.equals(box.watchSessionId) && candidate != null) {
            box.adminIce.add(candidate);
            box.updatedAt = Instant.now();
        }
    }

    public synchronized Map<String, Object> getSignalForCandidate(String loginId) {
        WebRtcSignalBox box = signalBoxes.get(normalize(loginId));
        if (box == null || box.offerSdp == null) {
            return Map.of();
        }
        if (box.updatedAt.isBefore(Instant.now().minusSeconds(120))) {
            signalBoxes.remove(normalize(loginId));
            return Map.of();
        }
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("watchSessionId", box.watchSessionId);
        res.put("offerSdp", box.offerSdp);
        res.put("offerType", box.offerType);
        res.put("adminIceCandidates", new ArrayList<>(box.adminIce));
        return res;
    }

    public synchronized void setCandidateAnswer(
            String loginId,
            String watchSessionId,
            String answerSdp,
            String answerType,
            List<Map<String, Object>> iceCandidates) {
        WebRtcSignalBox box = signalBoxes.get(normalize(loginId));
        if (box == null || watchSessionId == null || !watchSessionId.equals(box.watchSessionId)) {
            return;
        }
        if (answerSdp != null && !answerSdp.isBlank()) {
            box.answerSdp = answerSdp;
            box.answerType = answerType == null ? "answer" : answerType;
        }
        if (iceCandidates != null) {
            box.candidateIce.addAll(iceCandidates);
        }
        box.updatedAt = Instant.now();
    }

    public synchronized Map<String, Object> getSignalForAdmin(String loginId, String watchSessionId) {
        WebRtcSignalBox box = signalBoxes.get(normalize(loginId));
        if (box == null || (watchSessionId != null && !watchSessionId.equals(box.watchSessionId))) {
            return Map.of();
        }
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("watchSessionId", box.watchSessionId);
        if (box.answerSdp != null) {
            res.put("answerSdp", box.answerSdp);
            res.put("answerType", box.answerType);
        }
        res.put("candidateIceCandidates", new ArrayList<>(box.candidateIce));
        return res;
    }

    private String normalize(String loginId) {
        return loginId == null ? "" : loginId.trim().toUpperCase();
    }
}
