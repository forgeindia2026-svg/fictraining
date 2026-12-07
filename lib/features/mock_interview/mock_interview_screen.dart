import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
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
  static const int _answerLimitSeconds = 60;
  int _maxTurns = _defaultMaxTurns;

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final SpeechToText _stt = SpeechToText();
  StreamSubscription<void>? _audioCompleteSub;

  CameraController? _cameraController;
  bool _cameraReady = false;
  bool _isRecordingVideo = false;
  String? _cameraNote;

  bool _speechAvailable = false;
  bool _isMicListening = false;
  String? _micStatusNote;
  double _soundLevel = 0.0;
  _CallPhase _phase = _CallPhase.lobby;

  int _currentTurn = 0;
  String _currentAiPrompt = '';
  String _activeEngine = 'OLLAMA';
  String _liveSpokenTranscript = '';
  String _accumulatedAnswer = '';

  final List<Map<String, String>> _history = [];
  final Map<String, String> _qaTranscript = {};

  Timer? _callClockTimer;
  Timer? _answerCountdownTimer;
  int _callSecondsElapsed = 0;
  int _answerSecondsLeft = _answerLimitSeconds;

  @override
  void initState() {
    super.initState();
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
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _cameraNote = 'No webcam detected');
        return;
      }
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      CameraController ctrl = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: true,
      );
      try {
        await ctrl.initialize();
      } catch (_) {
        await ctrl.dispose();
        ctrl = CameraController(
          front,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await ctrl.initialize();
      }
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      bool recordingStarted = false;
      try {
        await ctrl.startVideoRecording();
        recordingStarted = true;
      } catch (_) {
        recordingStarted = false;
      }
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _cameraController = ctrl;
        _cameraReady = true;
        _isRecordingVideo = recordingStarted;
        _cameraNote = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      setState(() {
        _cameraReady = false;
        _cameraNote = msg.contains('MissingPluginException')
            ? 'Use Chrome / Android for live cam'
            : 'Camera permission needed';
      });
    }
  }

  Future<void> _initSpeech() async {
    try {
      final ok = await _stt.initialize(
        onStatus: (status) {
          if (!mounted) return;
          final active = status == 'listening';
          setState(() {
            _isMicListening = active;
            if (active) _micStatusNote = null;
          });
          if ((status == 'done' || status == 'notListening') &&
              _phase == _CallPhase.candidateListening) {
            if (_liveSpokenTranscript.isNotEmpty) {
              _accumulatedAnswer = _liveSpokenTranscript;
            }
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isMicListening = false;
            _micStatusNote = _friendlySpeechError(err.errorMsg);
          });
        },
      );
      if (mounted) {
        setState(() {
          _speechAvailable = ok;
          if (!ok) {
            _micStatusNote =
                'Browser speech recognition unavailable. Allow Microphone in Chrome & tap Mic.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _speechAvailable = false;
          _micStatusNote = 'Mic init error: $e';
        });
      }
    }
  }

  String _friendlySpeechError(String code) {
    final c = code.toLowerCase();
    if (c.contains('not-allowed') || c.contains('permission')) {
      return 'Microphone permission blocked in Chrome. Click the lock/mic icon in address bar → Allow, then tap Mic.';
    }
    if (c.contains('no-speech')) {
      return 'No speech heard yet — tap Mic and speak closer to your microphone.';
    }
    if (c.contains('audio-capture')) {
      return 'No working microphone detected — check your PC mic input settings.';
    }
    if (c.contains('network')) {
      return 'Chrome Speech-to-Text needs internet access. Check connection & tap Mic.';
    }
    return 'Mic paused ($code) — tap Mic button to speak.';
  }

  Future<void> _joinLiveInterview() async {
    _history.clear();
    _qaTranscript.clear();
    _currentTurn = 0;
    _maxTurns = _defaultMaxTurns;
    _callSecondsElapsed = 0;
    _liveSpokenTranscript = '';
    _accumulatedAnswer = '';

    setState(() => _phase = _CallPhase.aiThinking);

    _callClockTimer?.cancel();
    _callClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSecondsElapsed++);
    });

    await Future.wait([_initCamera(), _initSpeech()]);

    if (!mounted) return;
    await _runNextAiTurn();
  }

  Future<void> _runNextAiTurn() async {
    _answerCountdownTimer?.cancel();
    await _stopStt();

    final nextTurn = _currentTurn + 1;
    setState(() {
      _currentTurn = nextTurn;
      _phase = _CallPhase.aiThinking;
      _liveSpokenTranscript = '';
      _accumulatedAnswer = '';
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
      _answerSecondsLeft = _answerLimitSeconds;
    });

    _answerCountdownTimer?.cancel();
    _answerCountdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_answerSecondsLeft <= 1) {
        t.cancel();
        _submitCurrentAnswer(autoTriggered: true);
      } else {
        setState(() => _answerSecondsLeft--);
      }
    });

    await _startMicCapture();
  }

  Future<void> _startMicCapture() async {
    if (!_speechAvailable) {
      await _initSpeech();
    }
    if (!_speechAvailable || !mounted) return;
    try {
      if (_stt.isListening) {
        await _stt.stop();
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      final prefix = _accumulatedAnswer.trim();
      setState(() {
        _isMicListening = true;
        _micStatusNote = null;
      });
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: false,
        ),
        onSoundLevelChange: (level) {
          if (mounted) setState(() => _soundLevel = level);
        },
        onResult: (result) {
          if (!mounted || _phase != _CallPhase.candidateListening) return;
          final spoken = result.recognizedWords.trim();
          final merged = prefix.isEmpty ? spoken : '$prefix $spoken';
          setState(() {
            _liveSpokenTranscript = merged;
            _micStatusNote = null;
          });
          if (result.finalResult) {
            _accumulatedAnswer = merged;
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isMicListening = false;
          _micStatusNote = 'Tap Mic button to start speaking ($e)';
        });
      }
    }
  }

  Future<void> _stopStt() async {
    try {
      if (_stt.isListening) {
        await _stt.stop();
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isMicListening = false;
        _soundLevel = 0.0;
      });
    }
  }

  Future<void> _submitCurrentAnswer({bool autoTriggered = false}) async {
    _answerCountdownTimer?.cancel();
    await _stopStt();
    // Give Chrome Web Speech API a brief moment to flush final recognized words
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    final finalAnswer = _liveSpokenTranscript.trim().isNotEmpty
        ? _liveSpokenTranscript.trim()
        : _accumulatedAnswer.trim();

    if (finalAnswer.length < 8 && !autoTriggered) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please speak your answer into the microphone before submitting.',
          ),
        ),
      );
      await _beginCandidateListening();
      return;
    }

    final recorded = finalAnswer.isEmpty
        ? '(No voice response captured before timer expired)'
        : finalAnswer;

    _history.add({'role': 'candidate', 'text': recorded});
    _qaTranscript[_currentAiPrompt] = recorded;

    if (_currentTurn < _maxTurns) {
      await _runNextAiTurn();
    } else {
      await _concludeAndEvaluate();
    }
  }

  Future<void> _openNoMicFallbackDialog() async {
    final textCtrl = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Microphone Unavailable — Quick Reply'),
        content: TextField(
          controller: textCtrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Speak or enter your response for this turn...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(textCtrl.text.trim()),
            child: const Text('Submit Turn'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (submitted != null && submitted.length >= 8 && mounted) {
      setState(() => _liveSpokenTranscript = submitted);
      await _submitCurrentAnswer();
    }
  }

  Future<void> _concludeAndEvaluate() async {
    _callClockTimer?.cancel();
    _answerCountdownTimer?.cancel();
    await _stopStt();

    setState(() => _phase = _CallPhase.evaluating);
    final firstName = (widget.controller.candidate?.fullName ?? 'Candidate')
        .split(RegExp(r'\s+'))
        .first;
    final closingLine =
        'Thank you $firstName. That concludes your mock interview. I am preparing your evaluation scorecard now.';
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
    await widget.controller.evaluateConversationalTranscript(
      _qaTranscript,
      recordingUrl: recordingUrl,
    );
    await _disposeCamera();

    if (!mounted) return;
    setState(() => _phase = _CallPhase.completed);
  }

  Future<String?> _stopAndUploadRecording() async {
    if (_cameraController == null || !_isRecordingVideo) return null;
    try {
      if (!_cameraController!.value.isRecordingVideo) {
        _isRecordingVideo = false;
        return null;
      }
      final xfile = await _cameraController!.stopVideoRecording();
      _isRecordingVideo = false;
      if (!widget.controller.isLiveMode) return null;
      final bytes = await xfile.readAsBytes();
      if (bytes.isEmpty) return null;
      final loginTag = (widget.controller.candidate?.loginId ?? 'candidate')
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
      final fileName =
          '${loginTag}_mock_${DateTime.now().millisecondsSinceEpoch}.webm';
      return await widget.controller.apiClient.uploadCandidateMediaBytes(
        bytes: bytes,
        fileName: fileName,
        category: 'mock_interview',
      );
    } catch (_) {
      _isRecordingVideo = false;
      return null;
    }
  }

  Future<void> _endCallEarly() async {
    _callClockTimer?.cancel();
    _answerCountdownTimer?.cancel();
    await _stopStt();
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
    if (_cameraController != null) {
      if (_isRecordingVideo && _cameraController!.value.isRecordingVideo) {
        try {
          await _cameraController!.stopVideoRecording();
        } catch (_) {}
      }
      _isRecordingVideo = false;
      await _cameraController!.dispose();
      _cameraController = null;
      _cameraReady = false;
    }
  }

  String _formatClock(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _callClockTimer?.cancel();
    _answerCountdownTimer?.cancel();
    _audioCompleteSub?.cancel();
    _audioPlayer.dispose();
    _tts.stop();
    _stt.stop();
    _cameraController?.dispose();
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
                                    'Your turn — Speak naturally (${_formatClock(_answerSecondsLeft)} left)',
                                  _CallPhase.evaluating =>
                                    'Generating your Ollama AI HR Scorecard...',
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

                              // Candidate Live Spoken Captions (Read-only)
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
                                            _isMicListening
                                                ? Icons.graphic_eq_rounded
                                                : Icons.mic_off_rounded,
                                            color: _isMicListening
                                                ? const Color(0xFF34D399)
                                                : Colors.amberAccent,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _isMicListening
                                                ? 'MIC LISTENING${_soundLevel > 1 ? ' • VOICE DETECTED' : ''}'
                                                : 'MIC PAUSED — TAP SPEAK BUTTON BELOW',
                                            style: TextStyle(
                                              color: _isMicListening
                                                  ? const Color(0xFF34D399)
                                                  : Colors.amberAccent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _liveSpokenTranscript.isEmpty
                                            ? (_micStatusNote ??
                                                  'Listening to your voice... speak clearly into your microphone.')
                                            : _liveSpokenTranscript,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.92,
                                          ),
                                          fontSize: 13.5,
                                          fontStyle:
                                              _liveSpokenTranscript.isEmpty
                                              ? FontStyle.italic
                                              : FontStyle.normal,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextButton(
                                        onPressed: _openNoMicFallbackDialog,
                                        child: Text(
                                          _liveSpokenTranscript.isEmpty
                                              ? 'Mic not picking up? Tap here to reply'
                                              : 'Edit / Add via Text',
                                          style: TextStyle(
                                            color: Colors.amberAccent
                                                .withValues(alpha: 0.9),
                                            fontSize: 12,
                                          ),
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
                          if (isCandidateTurn)
                            _CallControlButton(
                              icon: _isMicListening
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              label: _isMicListening
                                  ? 'Listening'
                                  : 'Tap to Speak',
                              color: _isMicListening
                                  ? const Color(0xFFEF4444)
                                  : AppColors.accentBlue,
                              onTap: _isMicListening
                                  ? _stopStt
                                  : _startMicCapture,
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
                          if (_cameraReady && _cameraController != null)
                            FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width:
                                    _cameraController!
                                        .value
                                        .previewSize
                                        ?.height ??
                                    160,
                                height:
                                    _cameraController!
                                        .value
                                        .previewSize
                                        ?.width ??
                                    120,
                                child: CameraPreview(_cameraController!),
                              ),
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
                'Camera stays ON in Picture-in-Picture mode (Chrome / Android).',
          ),
          const _RuleRow(
            icon: Icons.record_voice_over_rounded,
            text:
                'AI speaks 4 conversational turns with live follow-up questions.',
          ),
          const _RuleRow(
            icon: Icons.timer_outlined,
            text:
                'Auto-Mic starts after each question (60s limit, no text editing).',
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
