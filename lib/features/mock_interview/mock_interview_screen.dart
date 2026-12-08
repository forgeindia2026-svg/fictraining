import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

enum _CallPhase {
  lobby,
  aiThinking,
  aiSpeaking,
  candidateListening,
  evaluating,
  completed,
}

class MockInterviewScreen extends StatefulWidget {
  const MockInterviewScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<MockInterviewScreen> createState() => _MockInterviewScreenState();
}

class _MockInterviewScreenState extends State<MockInterviewScreen> {
  static const int _defaultMaxTurns = 4;
  int _maxTurns = _defaultMaxTurns;

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<void>? _audioCompleteSub;

  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  MediaStream? _localStream;
  RTCPeerConnection? _peerConnection;
  MediaRecorder? _mediaRecorder;
  String? _recordingFilePath;
  String? _activeWatchSessionId;
  int _addedAdminIceCount = 0;

  bool _cameraReady = false;
  bool _isRecordingVideo = false;
  String? _cameraNote;
  String _evaluatingStatus = 'Uploading recorded interview video...';

  _CallPhase _phase = _CallPhase.lobby;

  int _currentTurn = 0;
  String _currentAiPrompt = '';
  String _activeEngine = 'OLLAMA';

  final List<Map<String, String>> _history = [];
  final Map<String, String> _qaTranscript = {};
  String? _initialPosterBase64;
  bool _posterSent = false;

  Timer? _callClockTimer;
  Timer? _answerElapsedTimer;
  Timer? _liveHeartbeatTimer;
  Timer? _signalPollTimer;
  int _callSecondsElapsed = 0;
  int _answerSecondsElapsed = 0;

  @override
  void initState() {
    super.initState();
    _localRenderer.initialize();
    _initTts();
    _audioCompleteSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted && _phase == _CallPhase.aiSpeaking) {
        _beginCandidateListening();
      }
    });
    if (widget.controller.mockInterviewResult != null) {
      _phase = _CallPhase.completed;
    }
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-IN');
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      _tts.setStartHandler(() {
        if (mounted && _phase != _CallPhase.evaluating) {
          setState(() => _phase = _CallPhase.aiSpeaking);
        }
      });
      _tts.setCompletionHandler(() {
        if (mounted && _phase == _CallPhase.aiSpeaking) {
          _beginCandidateListening();
        }
      });
      _tts.setErrorHandler((_) {
        if (mounted && _phase == _CallPhase.aiSpeaking) {
          _beginCandidateListening();
        }
      });
    } catch (_) {}
  }

  Future<void> _initCamera() async {
    try {
      await _disposeCamera();
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 320},
          'height': {'ideal': 240},
          'frameRate': {'ideal': 15},
        },
      });
      if (!mounted) {
        for (final t in stream.getTracks()) {
          await t.stop();
        }
        await stream.dispose();
        return;
      }
      _localStream = stream;
      _localRenderer.srcObject = stream;

      bool recordingStarted = false;
      final recorder = MediaRecorder();
      if (kIsWeb) {
        try {
          recorder.startWeb(stream, mimeType: 'video/webm');
          _mediaRecorder = recorder;
          recordingStarted = true;
        } catch (_) {
          recordingStarted = false;
        }
      } else {
        try {
          final dir = await getTemporaryDirectory();
          final path =
              '${dir.path}/fic_mock_${DateTime.now().millisecondsSinceEpoch}.mp4';
          final videoTrack = stream.getVideoTracks().isNotEmpty
              ? stream.getVideoTracks().first
              : null;
          await recorder.start(
            path,
            videoTrack: videoTrack,
            audioChannel: RecorderAudioChannel.INPUT,
          );
          _mediaRecorder = recorder;
          _recordingFilePath = path;
          recordingStarted = true;
        } catch (_) {
          recordingStarted = false;
        }
      }

      // Capture one clean poster thumbnail before interview begins
      if (stream.getVideoTracks().isNotEmpty) {
        try {
          final buf = await stream.getVideoTracks().first.captureFrame();
          final b = buf.asUint8List();
          if (b.isNotEmpty && b.length < 400000) {
            _initialPosterBase64 = base64Encode(b);
            _posterSent = false;
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _cameraReady = true;
        _isRecordingVideo = recordingStarted;
        _cameraNote = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraReady = false;
        _cameraNote = 'Tap to enable camera';
      });
    }
  }

  Future<void> _pollWebRtcSignal() async {
    if (!widget.controller.isLiveMode || _localStream == null) return;
    if (_phase == _CallPhase.lobby || _phase == _CallPhase.completed) return;
    final sig = await widget.controller.apiClient.fetchLiveWebRtcSignal();
    final watchId = (sig['watchSessionId'] ?? '').toString();
    final offerSdp = (sig['offerSdp'] ?? '').toString();
    final offerType = (sig['offerType'] ?? 'offer').toString();
    if (watchId.isEmpty || offerSdp.isEmpty) return;

    if (watchId != _activeWatchSessionId) {
      _activeWatchSessionId = watchId;
      _addedAdminIceCount = 0;
      await _peerConnection?.close();
      _peerConnection = null;

      final pc = await createPeerConnection({
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'stun:stun1.l.google.com:19302'},
          {'urls': 'stun:stun2.l.google.com:19302'},
          {'urls': 'stun:stun3.l.google.com:19302'},
          {'urls': 'stun:stun.cloudflare.com:3478'},
        ],
      });
      _peerConnection = pc;

      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }

      pc.onIceCandidate = (RTCIceCandidate cand) {
        if (cand.candidate == null || _activeWatchSessionId != watchId) return;
        unawaited(
          widget.controller.apiClient.postCandidateWebRtcSignal(
            watchSessionId: watchId,
            iceCandidates: [
              {
                'candidate': cand.candidate,
                'sdpMid': cand.sdpMid,
                'sdpMLineIndex': cand.sdpMLineIndex,
              },
            ],
          ),
        );
      };

      await pc.setRemoteDescription(RTCSessionDescription(offerSdp, offerType));
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      await widget.controller.apiClient.postCandidateWebRtcSignal(
        watchSessionId: watchId,
        answerSdp: answer.sdp,
        answerType: answer.type,
      );
    }

    final pc = _peerConnection;
    final adminIce = sig['adminIceCandidates'] as List<dynamic>? ?? [];
    if (pc != null && adminIce.length > _addedAdminIceCount) {
      for (var i = _addedAdminIceCount; i < adminIce.length; i++) {
        final raw = adminIce[i] as Map<String, dynamic>;
        final cStr = raw['candidate']?.toString();
        if (cStr != null && cStr.isNotEmpty) {
          try {
            await pc.addCandidate(
              RTCIceCandidate(
                cStr,
                raw['sdpMid']?.toString(),
                (raw['sdpMLineIndex'] as num?)?.toInt(),
              ),
            );
          } catch (_) {}
        }
      }
      _addedAdminIceCount = adminIce.length;
    }
  }

  Future<void> _pushLiveMonitorStatus() async {
    if (!widget.controller.isLiveMode) return;
    if (_phase == _CallPhase.lobby || _phase == _CallPhase.completed) return;
    final snap = !_posterSent ? _initialPosterBase64 : null;
    if (snap != null) _posterSent = true;
    await widget.controller.apiClient.sendLiveInterviewStatus(
      currentTurn: _currentTurn,
      maxTurns: _maxTurns,
      currentQuestion: _currentAiPrompt,
      phase: _phase.name.toUpperCase(),
      elapsedSeconds: _callSecondsElapsed,
      recordingVideo: _isRecordingVideo,
      snapshotBase64: snap,
    );
  }

  Future<void> _joinLiveInterview() async {
    _history.clear();
    _qaTranscript.clear();
    _initialPosterBase64 = null;
    _posterSent = false;
    _currentTurn = 0;
    _maxTurns = _defaultMaxTurns;
    _callSecondsElapsed = 0;
    _activeWatchSessionId = null;
    _addedAdminIceCount = 0;

    setState(() => _phase = _CallPhase.aiThinking);

    _callClockTimer?.cancel();
    _callClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSecondsElapsed++);
    });

    await _initCamera();
    if (!mounted) return;

    // Stream live interview status & poll for Admin WebRTC Watch requests
    _liveHeartbeatTimer?.cancel();
    _liveHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pushLiveMonitorStatus(),
    );
    _signalPollTimer?.cancel();
    _signalPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pollWebRtcSignal(),
    );
    unawaited(_pushLiveMonitorStatus());

    await _runNextAiTurn();
  }

  Future<void> _runNextAiTurn() async {
    _answerElapsedTimer?.cancel();

    final nextTurn = _currentTurn + 1;
    setState(() {
      _currentTurn = nextTurn;
      _phase = _CallPhase.aiThinking;
    });

    final turnRes = await widget.controller.fetchNextAiTurn(
      history: List.of(_history),
      turnNumber: nextTurn,
      maxTurns: _maxTurns,
    );
    if (!mounted) return;

    _currentAiPrompt = turnRes.reply;
    _activeEngine = turnRes.engine;
    if (turnRes.maxTurns != null && turnRes.maxTurns! > 0) {
      _maxTurns = turnRes.maxTurns!;
    }
    _history.add({'role': 'ai', 'text': _currentAiPrompt});

    setState(() => _phase = _CallPhase.aiSpeaking);
    unawaited(_pushLiveMonitorStatus());
    await _speakPrompt(_currentAiPrompt);
  }

  Future<void> _speakPrompt(String text) async {
    // 1. Prefer real Indian-English Neural Human Voice MP3 from Spring Boot + fic-tts
    if (widget.controller.isLiveMode) {
      try {
        await _audioPlayer.stop();
        final mp3Bytes = await widget.controller.apiClient
            .synthesizeNeuralVoice(text);
        if (!mounted) return;
        await _audioPlayer.play(BytesSource(mp3Bytes, mimeType: 'audio/mpeg'));
        return;
      } catch (_) {
        // Gracefully fall back to device TTS below
      }
    }

    // 2. Device TTS fallback (Offline Demo Mode or TTS service unreachable)
    try {
      await _tts.stop();
      final res = await _tts.speak(text);
      if (res != 1 && mounted && _phase == _CallPhase.aiSpeaking) {
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (mounted && _phase == _CallPhase.aiSpeaking) {
            _beginCandidateListening();
          }
        });
      }
    } catch (_) {
      if (mounted && _phase == _CallPhase.aiSpeaking) {
        _beginCandidateListening();
      }
    }
  }

  Future<void> _beginCandidateListening() async {
    if (!mounted) return;
    setState(() {
      _phase = _CallPhase.candidateListening;
      _answerSecondsElapsed = 0;
    });
    unawaited(_pushLiveMonitorStatus());

    _answerElapsedTimer?.cancel();
    _answerElapsedTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _answerSecondsElapsed++);
    });
  }

  Future<void> _submitCurrentAnswer() async {
    _answerElapsedTimer?.cancel();
    if (!mounted) return;

    final answeredSec = _answerSecondsElapsed < 1 ? 1 : _answerSecondsElapsed;
    final recordedNote =
        'Candidate answered Q$_currentTurn on live recorded camera video + audio (${answeredSec}s).';

    _history.add({'role': 'candidate', 'text': recordedNote});
    _qaTranscript[_currentAiPrompt] = recordedNote;

    if (_currentTurn < _maxTurns) {
      await _runNextAiTurn();
    } else {
      await _concludeAndEvaluate();
    }
  }

  Future<void> _concludeAndEvaluate() async {
    _callClockTimer?.cancel();
    _answerElapsedTimer?.cancel();
    _liveHeartbeatTimer?.cancel();
    _signalPollTimer?.cancel();

    setState(() {
      _phase = _CallPhase.evaluating;
      _evaluatingStatus = 'Stopping & uploading recorded interview video...';
    });
    final firstName = (widget.controller.candidate?.fullName ?? 'Candidate')
        .split(RegExp(r'\s+'))
        .first;
    final closingLine =
        'Thank you $firstName. Your recorded interview video is being uploaded for Admin review.';
    if (widget.controller.isLiveMode) {
      try {
        final mp3 = await widget.controller.apiClient.synthesizeNeuralVoice(
          closingLine,
        );
        await _audioPlayer.play(BytesSource(mp3, mimeType: 'audio/mpeg'));
      } catch (_) {}
    } else {
      try {
        await _tts.speak(closingLine);
      } catch (_) {}
    }

    final recordingUrl = await _stopAndUploadRecording();
    if (mounted) {
      setState(() {
        _evaluatingStatus = recordingUrl != null
            ? 'Full video uploaded! Saving interview scorecard...'
            : 'Saving interview scorecard...';
      });
    }
    await widget.controller.evaluateConversationalTranscript(
      _qaTranscript,
      recordingUrl: recordingUrl,
    );
    if (widget.controller.isLiveMode) {
      unawaited(widget.controller.apiClient.clearLiveInterviewStatus());
    }
    await _disposeCamera();

    if (!mounted) return;
    setState(() => _phase = _CallPhase.completed);
  }

  Future<String?> _stopAndUploadRecording() async {
    if (_mediaRecorder == null || !_isRecordingVideo) return null;
    try {
      final stopResult = await _mediaRecorder!.stop();
      _isRecordingVideo = false;
      _mediaRecorder = null;
      if (!widget.controller.isLiveMode) return null;

      final loginTag = (widget.controller.candidate?.loginId ?? 'candidate')
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');

      if (kIsWeb) {
        final blobUrl = stopResult?.toString() ?? '';
        if (blobUrl.isEmpty) return null;
        final res = await http.get(Uri.parse(blobUrl));
        final bytes = res.bodyBytes;
        if (bytes.isEmpty) return null;
        final mb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
        if (mounted) {
          setState(
            () => _evaluatingStatus = 'Uploading full interview video ($mb MB)...',
          );
        }
        final fileName =
            '${loginTag}_mock_${DateTime.now().millisecondsSinceEpoch}.webm';
        return await widget.controller.apiClient.uploadCandidateMediaBytes(
          bytes: bytes,
          fileName: fileName,
          category: 'mock_interview',
        );
      }

      // Give Android VideoFileRenderer a brief moment to finalize the MP4 moov atom on disk
      await Future<void>.delayed(const Duration(milliseconds: 900));
      final path = _recordingFilePath;
      if (path == null || path.isEmpty) return null;

      final file = File(path);
      if (!await file.exists()) return null;
      final sizeBytes = await file.length();
      if (sizeBytes <= 0) return null;

      final mb = (sizeBytes / (1024 * 1024)).toStringAsFixed(1);
      if (mounted) {
        setState(
          () => _evaluatingStatus = 'Uploading full interview video ($mb MB)...',
        );
      }
      final fileName =
          '${loginTag}_mock_${DateTime.now().millisecondsSinceEpoch}.mp4';

      return await widget.controller.apiClient.uploadCandidateMediaFile(
        filePath: path,
        fileName: fileName,
        category: 'mock_interview',
      );
    } catch (e) {
      _isRecordingVideo = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Video upload warning: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return null;
    }
  }

  Future<void> _endCallEarly() async {
    _callClockTimer?.cancel();
    _answerElapsedTimer?.cancel();
    _liveHeartbeatTimer?.cancel();
    _signalPollTimer?.cancel();
    if (widget.controller.isLiveMode) {
      unawaited(widget.controller.apiClient.clearLiveInterviewStatus());
    }
    try {
      await _tts.stop();
      await _audioPlayer.stop();
    } catch (_) {}
    await _disposeCamera();
    if (mounted) {
      setState(() {
        _phase = widget.controller.mockInterviewResult != null
            ? _CallPhase.completed
            : _CallPhase.lobby;
      });
    }
  }

  Future<void> _disposeCamera() async {
    if (_mediaRecorder != null && _isRecordingVideo) {
      try {
        await _mediaRecorder!.stop();
      } catch (_) {}
    }
    _mediaRecorder = null;
    _isRecordingVideo = false;
    _activeWatchSessionId = null;
    _addedAdminIceCount = 0;
    try {
      await _peerConnection?.close();
    } catch (_) {}
    _peerConnection = null;
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        try {
          await track.stop();
        } catch (_) {}
      }
      try {
        await _localStream!.dispose();
      } catch (_) {}
      _localStream = null;
    }
    _localRenderer.srcObject = null;
    _cameraReady = false;
  }

  String _formatClock(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _callClockTimer?.cancel();
    _answerElapsedTimer?.cancel();
    _liveHeartbeatTimer?.cancel();
    _signalPollTimer?.cancel();
    _audioCompleteSub?.cancel();
    _audioPlayer.dispose();
    _tts.stop();
    unawaited(_disposeCamera());
    _localRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final bankName = widget.controller.candidate?.bank.name ?? 'HDFC Bank';
        final result = widget.controller.mockInterviewResult;

        if (_phase == _CallPhase.lobby || _phase == _CallPhase.completed) {
          return Scaffold(
            appBar: AppBar(title: const Text('AI Video Mock Interview')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _PreCallLobbyCard(
                  bankName: bankName,
                  isLiveApi: widget.controller.isLiveMode,
                  hasPreviousResult: result != null,
                  onJoinCall: _joinLiveInterview,
                ),
                if (result != null) ...[
                  const SizedBox(height: 16),
                  _InterviewScoreCard(result: result),
                  if (result.passed) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Back to Roadmap — Grooming Unlocked'),
                    ),
                  ],
                ],
              ],
            ),
          );
        }

        // Full-Screen Zoom / Google Meet Style Live AI Interview Call
        final isAiActive =
            _phase == _CallPhase.aiSpeaking ||
            _phase == _CallPhase.aiThinking ||
            _phase == _CallPhase.evaluating;
        final isCandidateTurn = _phase == _CallPhase.candidateListening;

        return Scaffold(
          backgroundColor: const Color(0xFF0B1120),
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Top Proctoring & Call Status Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.redAccent.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.fiber_manual_record,
                                  size: 10,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'REC • ${_formatClock(_callSecondsElapsed)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Question $_currentTurn / $_maxTurns',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _activeEngine,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Center Stage: AI HR Interviewer Avatar + Live Captions
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isAiActive
                                        ? const Color(0xFF38BDF8)
                                        : Colors.white.withValues(alpha: 0.2),
                                    width: isAiActive ? 3.5 : 1.5,
                                  ),
                                  boxShadow: isAiActive
                                      ? [
                                          BoxShadow(
                                            color: const Color(
                                              0xFF38BDF8,
                                            ).withValues(alpha: 0.45),
                                            blurRadius: 32,
                                            spreadRadius: 4,
                                          ),
                                        ]
                                      : [],
                                ),
                                child: CircleAvatar(
                                  radius: 52,
                                  backgroundColor: AppColors.royalBlue,
                                  child: Icon(
                                    _phase == _CallPhase.evaluating ||
                                            _phase == _CallPhase.aiThinking
                                        ? Icons.psychology_rounded
                                        : Icons.support_agent_rounded,
                                    color: Colors.white,
                                    size: 52,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Priya • $bankName AI HR Panel',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                switch (_phase) {
                                  _CallPhase.aiThinking =>
                                    'AI Interviewer is thinking of your next follow-up...',
                                  _CallPhase.aiSpeaking =>
                                    'AI Interviewer is speaking...',
                                  _CallPhase.candidateListening =>
                                    'Your turn — Speak naturally (${_formatClock(_answerSecondsElapsed)})',
                                  _CallPhase.evaluating => _evaluatingStatus,
                                  _ => '',
                                },
                                style: TextStyle(
                                  color: isCandidateTurn
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF38BDF8),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 20),

                              // AI Closed Captions Box
                              if (_currentAiPrompt.isNotEmpty &&
                                  _phase != _CallPhase.evaluating)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '"$_currentAiPrompt"',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),

                              // Candidate Live Recording Indicator (Video + Audio)
                              if (isCandidateTurn) ...[
                                const SizedBox(height: 16),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0D9488,
                                    ).withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(
                                        0xFF34D399,
                                      ).withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            _isRecordingVideo
                                                ? Icons.fiber_manual_record_rounded
                                                : Icons.videocam_rounded,
                                            color: _isRecordingVideo
                                                ? const Color(0xFFEF4444)
                                                : const Color(0xFF34D399),
                                            size: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _isRecordingVideo
                                                ? 'RECORDING VIDEO + AUDIO • ADMIN MONITOR LIVE'
                                                : 'YOUR TURN — SPEAK ON CAMERA',
                                            style: const TextStyle(
                                              color: Color(0xFF34D399),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Speak your answer clearly while looking at the camera. Tap "${_currentTurn >= _maxTurns ? 'Finish Call' : 'Done Answer'}" below when finished — your full video & voice will be saved for Admin review.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              if (_phase == _CallPhase.aiThinking ||
                                  _phase == _CallPhase.evaluating) ...[
                                const SizedBox(height: 22),
                                const CircularProgressIndicator(
                                  color: Color(0xFF38BDF8),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Bottom Video-Call Action Bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _CallControlButton(
                            icon: Icons.volume_up_rounded,
                            label: 'Replay',
                            color: Colors.white.withValues(alpha: 0.14),
                            onTap:
                                _currentAiPrompt.isEmpty ||
                                    _phase == _CallPhase.evaluating
                                ? null
                                : () {
                                    setState(
                                      () => _phase = _CallPhase.aiSpeaking,
                                    );
                                    _speakPrompt(_currentAiPrompt);
                                  },
                          ),
                          _CallControlButton(
                            icon: Icons.check_rounded,
                            label: _currentTurn >= _maxTurns
                                ? 'Finish Call'
                                : 'Done Answer',
                            color: isCandidateTurn
                                ? AppColors.success
                                : Colors.white.withValues(alpha: 0.1),
                            onTap: isCandidateTurn
                                ? () => _submitCurrentAnswer()
                                : null,
                          ),
                          _CallControlButton(
                            icon: Icons.call_end_rounded,
                            label: 'End Call',
                            color: AppColors.danger,
                            onTap: _endCallEarly,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Top-Right Floating Picture-in-Picture (PiP) Candidate Camera
                Positioned(
                  top: 56,
                  right: 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 112,
                      height: 150,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_cameraReady && _localStream != null)
                            RTCVideoView(
                              _localRenderer,
                              mirror: true,
                              objectFit: RTCVideoViewObjectFit
                                  .RTCVideoViewObjectFitCover,
                            )
                          else
                            InkWell(
                              onTap: _initCamera,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.videocam_off_rounded,
                                      color: Colors.white60,
                                      size: 24,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _cameraNote ?? 'Cam Off',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white60,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Positioned(
                            bottom: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _cameraReady ? 'YOU • LIVE' : 'YOU',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CallControlButton extends StatelessWidget {
  const _CallControlButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(28),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreCallLobbyCard extends StatelessWidget {
  const _PreCallLobbyCard({
    required this.bankName,
    required this.isLiveApi,
    required this.hasPreviousResult,
    required this.onJoinCall,
  });

  final String bankName;
  final bool isLiveApi;
  final bool hasPreviousResult;
  final VoidCallback onJoinCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1120), AppColors.navy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.accentBlue,
                child: Icon(
                  Icons.support_agent_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$bankName AI HR Panel',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isLiveApi
                          ? 'Powered by Live Ollama Local AI'
                          : 'Offline Demo Interviewer',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _RuleRow(
            icon: Icons.videocam_rounded,
            text:
                'Full continuous Video + Audio recording (Chrome / Android) saved for Admin review.',
          ),
          const _RuleRow(
            icon: Icons.record_voice_over_rounded,
            text:
                'AI HR Panel asks Admin-configured banking interview questions.',
          ),
          const _RuleRow(
            icon: Icons.all_inclusive_rounded,
            text:
                'No time limit per question — speak freely and tap Done Answer when ready.',
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            onPressed: onJoinCall,
            icon: const Icon(Icons.video_call_rounded),
            label: Text(
              hasPreviousResult
                  ? 'Retake Live AI Video Interview'
                  : 'Join Live AI Video Interview',
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF38BDF8), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InterviewScoreCard extends StatelessWidget {
  const _InterviewScoreCard({required this.result});

  final MockInterviewResult result;

  @override
  Widget build(BuildContext context) {
    final color = result.passed ? AppColors.success : AppColors.danger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      result.passed
                          ? Icons.verified_rounded
                          : Icons.cancel_rounded,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.passed
                            ? 'Mock Interview Passed (${result.overallScore.toStringAsFixed(1)}%)'
                            : 'Interview Not Passed (${result.overallScore.toStringAsFixed(1)}%) — Retry Required',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MetricPill(
                      label: 'Communication',
                      value: '${result.communicationScore.toStringAsFixed(0)}%',
                    ),
                    const SizedBox(width: 8),
                    _MetricPill(
                      label: 'Banking Domain',
                      value: '${result.domainScore.toStringAsFixed(0)}%',
                    ),
                    const SizedBox(width: 8),
                    _MetricPill(
                      label: 'Confidence',
                      value: '${result.confidenceScore.toStringAsFixed(0)}%',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  result.feedback,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (result.strengths.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Key Strengths',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...result.strengths.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              s,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (result.improvements.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Areas to Improve',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...result.improvements.map(
                    (imp) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.arrow_circle_right_outlined,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              imp,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Verified Real-Time Engine: ${result.engineLabel}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (result.questionEvaluations.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Question-by-Question AI Analysis',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(result.questionEvaluations.length, (i) {
            final item = result.questionEvaluations[i];
            final qColor = item.score >= 70
                ? AppColors.success
                : item.score >= 50
                ? AppColors.warning
                : AppColors.danger;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'QUESTION ${i + 1}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.royalBlue,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: qColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${item.score.toStringAsFixed(0)} / 100',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: qColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your Spoken Answer:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.candidateAnswer.isEmpty
                                  ? '(No answer recorded)'
                                  : '"${item.candidateAnswer}"',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.psychology_rounded,
                            size: 16,
                            color: qColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'AI Critique: ${item.critique}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
