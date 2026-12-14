import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../core/widgets/lesson_thumbnail_banner.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

class BankPrepScreen extends StatefulWidget {
  const BankPrepScreen({
    super.key,
    required this.controller,
    this.initialModuleIndex,
  });

  final TrainingController controller;
  final int? initialModuleIndex;

  @override
  State<BankPrepScreen> createState() => _BankPrepScreenState();
}

class _BankPrepScreenState extends State<BankPrepScreen> {
  int _selectedDay = 1;
  bool _openedInitialModule = false;

  @override
  void initState() {
    super.initState();
    final idx = widget.initialModuleIndex;
    if (idx != null &&
        idx >= 0 &&
        idx < widget.controller.bankPrepModules.length &&
        widget.controller.isBankPrepLessonUnlocked(idx)) {
      _selectedDay = widget.controller.bankPrepModules[idx].dayNumber;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _openedInitialModule) return;
        _openedInitialModule = true;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => _LessonPlayerScreen(
              controller: widget.controller,
              moduleIndex: idx,
            ),
          ),
        );
      });
    } else if (widget.controller.unlockedBankPrepModules.isNotEmpty) {
      // Default to the day of the candidate's current active lesson
      _selectedDay = widget.controller.unlockedBankPrepModules.last.dayNumber;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final bank = widget.controller.candidate!.bank;
        final allModules = widget.controller.bankPrepModules;
        final unlockedModules = widget.controller.unlockedBankPrepModules;
        final distinctDays =
            unlockedModules.map((m) => m.dayNumber).toSet().toList()..sort();
        final activeDay = distinctDays.contains(_selectedDay)
            ? _selectedDay
            : (distinctDays.isNotEmpty ? distinctDays.last : 1);
        final dayModules =
            unlockedModules.where((m) => m.dayNumber == activeDay).toList();

        String dayLabelFor(int dayNum) {
          for (final m in allModules) {
            if (m.dayNumber == dayNum &&
                m.dayTitle != null &&
                m.dayTitle!.trim().isNotEmpty) {
              return 'Day $dayNum • ${m.dayTitle!.trim()}';
            }
          }
          return 'Day $dayNum';
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              '${bank.name} Prep Course',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              if (widget.controller.isLiveMode)
                IconButton(
                  tooltip: 'Refresh from Admin Server',
                  onPressed: () => widget.controller.refreshFromBackend(),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF1E1B4B),
                    Color(0xFF312E81),
                    Color(0xFF1D4ED8),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Dynamic Multi-Day Selector (Admin-Controlled Unlimited Days & Custom Names)
              if (distinctDays.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < distinctDays.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _DayTabPill(
                          label: dayLabelFor(distinctDays[i]),
                          selected: activeDay == distinctDays[i],
                          onTap: () =>
                              setState(() => _selectedDay = distinctDays[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Rich Lesson Cards (Tap to open Full Interactive Lesson Player!)
              if (dayModules.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_upload_outlined,
                          size: 44,
                          color: AppColors.accentBlue,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No Training Videos or PDFs Uploaded Yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Upload Day-wise Videos or PDFs in the FIC Admin Portal, then tap Refresh below to load them immediately.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () =>
                              widget.controller.refreshFromBackend(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Refresh Training Materials'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...List.generate(dayModules.length, (idx) {
                  final module = dayModules[idx];
                  final globalIndex = allModules.indexOf(module);
                  return _RichLessonCard(
                    lessonNumber: globalIndex + 1,
                    module: module,
                    isLiveMode: widget.controller.isLiveMode,
                    onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _LessonPlayerScreen(
                          controller: widget.controller,
                          moduleIndex: globalIndex,
                        ),
                      ),
                    ),
                  );
                }),

              if (widget.controller.isBankPrepComplete) ...[
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.verified_rounded),
                  label: const Text('All Lessons Done — Go to Assessment'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DayTabPill extends StatelessWidget {
  const _DayTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                )
              : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.border,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RichLessonCard extends StatelessWidget {
  const _RichLessonCard({
    required this.lessonNumber,
    required this.module,
    required this.isLiveMode,
    required this.onOpen,
  });

  final int lessonNumber;
  final StudyModule module;
  final bool isLiveMode;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final accent =
        module.isCompleted ? AppColors.success : AppColors.accentBlue;
    final palette = _lessonBannerPalette(lessonNumber);
    final bannerIcon = _lessonBannerIcon(lessonNumber);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: module.isCompleted
                    ? AppColors.success.withValues(alpha: 0.35)
                    : const Color(0xFFE2E8F0),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 16:9 YouTube-Style Custom or Auto Video Thumbnail Banner
                LessonThumbnailBanner(
                  height: 146,
                  borderRadius: 14,
                  palette: palette,
                  fallbackIcon: bannerIcon,
                  topLeftBadge: 'LESSON $lessonNumber • DAY ${module.dayNumber}',
                  topRightDuration: module.durationLabel,
                  isCompleted: module.isCompleted,
                  thumbnailUrl: module.thumbnailUrl,
                  videoUrl: module.videoUrl,
                ),
                const SizedBox(height: 12),
                // Crisp Bold Course / Lesson Title
                Text(
                  module.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Forge India Connect • Banking Training Track',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                // Compact Feature Pills (reflect only real uploaded assets in Live Mode)
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    if ((module.videoUrl ?? '').trim().isNotEmpty)
                      const _MiniTag(
                        icon: Icons.play_circle_filled_rounded,
                        label: 'Video Lecture',
                      ),
                    if ((module.pdfUrl ?? '').trim().isNotEmpty || !isLiveMode)
                      const _MiniTag(
                        icon: Icons.picture_as_pdf_rounded,
                        label: 'PDF Notes',
                      ),
                    if (module.allDemoQuestions.isNotEmpty || !isLiveMode)
                      _MiniTag(
                        icon: Icons.quiz_outlined,
                        label: module.allDemoQuestions.length > 1
                            ? '${module.allDemoQuestions.length} Quiz Qs'
                            : 'Quick Check',
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: module.isCompleted
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        module.isCompleted ? 'Completed' : 'Included Module',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: module.isCompleted
                              ? const Color(0xFF059669)
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      module.isCompleted
                          ? 'Review Lesson →'
                          : 'Start Lesson →',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Color> _lessonBannerPalette(int index) {
    switch (index % 4) {
      case 1:
        return const [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF0EA5E9)];
      case 2:
        return const [Color(0xFF064E3B), Color(0xFF0D9488), Color(0xFF10B981)];
      case 3:
        return const [Color(0xFF312E81), Color(0xFF6D28D9), Color(0xFFA855F7)];
      default:
        return const [Color(0xFF7C2D12), Color(0xFFD97706), Color(0xFFF59E0B)];
    }
  }

  IconData _lessonBannerIcon(int index) {
    switch (index % 4) {
      case 1:
        return Icons.account_balance_rounded;
      case 2:
        return Icons.verified_user_rounded;
      case 3:
        return Icons.trending_up_rounded;
      default:
        return Icons.handshake_rounded;
    }
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.royalBlue),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.royalBlue,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-Screen Interactive Lesson Player (Audio Briefing + Concept Cards + Flip Flashcards + Mini Quiz)
class _LessonPlayerScreen extends StatefulWidget {
  const _LessonPlayerScreen({
    required this.controller,
    required this.moduleIndex,
  });

  final TrainingController controller;
  final int moduleIndex;

  @override
  State<_LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<_LessonPlayerScreen>
    with WidgetsBindingObserver {
  final FlutterTts _tts = FlutterTts();
  VideoPlayerController? _videoController;
  bool _videoInitialized = false;
  bool _videoMuted = false;
  String? _videoError;

  /// Anti-skip: furthest point the candidate has genuinely watched.
  Duration _maxWatched = Duration.zero;
  bool _videoWatchedFully = false;
  bool _enforcingSeek = false;

  /// Lessons already watched fully or completed earlier can be scrubbed freely.
  bool get _skipLocked {
    final modules = widget.controller.bankPrepModules;
    if (_currentIndex < 0 || _currentIndex >= modules.length) return true;
    final current = modules[_currentIndex];
    return !current.isCompleted &&
        !widget.controller.isBankPrepVideoWatched(current.id);
  }

  void _onVideoTick() {
    final ctrl = _videoController;
    if (ctrl == null || !mounted) return;
    final v = ctrl.value;
    if (!v.isInitialized) return;

    // Never allow fast-forward playback speeds.
    if (v.playbackSpeed != 1.0) {
      ctrl.setPlaybackSpeed(1.0);
    }

    if (_skipLocked && !_videoWatchedFully && !_enforcingSeek) {
      final pos = v.position;
      // Forward jump detected (scrub / seek / skip) -> snap back.
      if (pos > _maxWatched + const Duration(milliseconds: 2500)) {
        _enforcingSeek = true;
        ctrl.seekTo(_maxWatched).whenComplete(() => _enforcingSeek = false);
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Skipping is disabled. Please watch the full lesson video.',
                ),
                duration: Duration(seconds: 2),
              ),
            );
        }
        return;
      }
      if (pos > _maxWatched) _maxWatched = pos;
    }

    final dur = v.duration;
    if (!_videoWatchedFully &&
        dur > Duration.zero &&
        (v.position >= dur - const Duration(milliseconds: 800) ||
            (v.isCompleted))) {
      _videoWatchedFully = true;
      final modules = widget.controller.bankPrepModules;
      if (_currentIndex >= 0 && _currentIndex < modules.length) {
        widget.controller.markBankPrepVideoWatched(modules[_currentIndex].id);
      }
    }
    setState(() {});
  }

  void _resetVideoToStart() {
    final ctrl = _videoController;
    _maxWatched = Duration.zero;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    ctrl.pause();
    _enforcingSeek = true;
    ctrl.seekTo(Duration.zero).whenComplete(() => _enforcingSeek = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Candidate left the app mid-video -> restart lesson video from beginning.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_skipLocked && !_videoWatchedFully) {
        _resetVideoToStart();
        _restartedFromBackground = true;
      } else {
        _videoController?.pause();
      }
    } else if (state == AppLifecycleState.resumed &&
        _restartedFromBackground) {
      _restartedFromBackground = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You left the lesson, so the video restarted from the beginning.',
            ),
          ),
        );
        setState(() {});
      }
    }
  }

  bool _restartedFromBackground = false;
  bool _showInlineControls = true;
  Timer? _inlineControlsTimer;

  void _scheduleInlineAutoHide() {
    _inlineControlsTimer?.cancel();
    if (_videoController != null && _videoController!.value.isPlaying) {
      _inlineControlsTimer = Timer(const Duration(seconds: 3), () {
        if (mounted &&
            _videoController != null &&
            _videoController!.value.isPlaying) {
          setState(() => _showInlineControls = false);
        }
      });
    }
  }

  void _toggleInlineControls() {
    setState(() => _showInlineControls = !_showInlineControls);
    if (_showInlineControls) {
      _scheduleInlineAutoHide();
    } else {
      _inlineControlsTimer?.cancel();
    }
  }

  late int _currentIndex;
  bool _isPlayingAudio = false;

  void _advanceToNextLessonOrFinish(StudyModule module, List<StudyModule> modules) {
    widget.controller.markBankPrepModuleCompleted(module.id);
    _tts.stop();
    _videoController?.pause();
    if (_currentIndex < modules.length - 1) {
      setState(() {
        _isPlayingAudio = false;
        _currentIndex++;
      });
      _initVideoForCurrent();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.moduleIndex;
    WidgetsBinding.instance.addObserver(this);
    _tts.setLanguage('en-IN');
    _tts.setSpeechRate(0.48);
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isPlayingAudio = false);
    });
    _initVideoForCurrent();
  }

  Future<void> _initVideoForCurrent() async {
    _videoController?.removeListener(_onVideoTick);
    await _videoController?.dispose();
    _videoController = null;
    _maxWatched = Duration.zero;
    final module = widget.controller.bankPrepModules[_currentIndex];
    _videoWatchedFully = widget.controller.isBankPrepVideoWatched(module.id);
    _enforcingSeek = false;
    if (mounted) {
      setState(() {
        _videoInitialized = false;
        _videoError = null;
      });
    }
    final url = module.videoUrl;
    if (url == null || url.isEmpty) return;

    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      await ctrl.initialize();
      ctrl.addListener(_onVideoTick);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _videoController = ctrl;
        _videoInitialized = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _videoError =
              'Video stream unavailable on this platform/network — use Audio Briefing & Study Notes below.';
        });
      }
    }
  }

  @override
  void dispose() {
    _inlineControlsTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _tts.stop();
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    super.dispose();
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openPdfStudySheet(StudyModule module) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PdfDocumentViewerScreen(
          module: module,
          bankName: widget.controller.candidate?.bank.name ?? 'HDFC Bank',
        ),
      ),
    );
  }

  Future<void> _toggleAudioBrief(StudyModule module) async {
    if (_isPlayingAudio) {
      await _tts.stop();
      setState(() => _isPlayingAudio = false);
      return;
    }
    setState(() => _isPlayingAudio = true);
    final script =
        '${module.title}. ${module.summary} Key takeaways: ${module.keyPoints.join('. ')}.';
    await _tts.speak(script);
  }

  ({
    String term,
    String answer,
    String proTip,
    String quizQ,
    List<String> quizOptions,
    int correctIdx,
  }) _lessonExtras(String moduleId) {
    return switch (moduleId) {
      'bp-1' => (
          term: 'What is CASA Ratio & why does HDFC Bank focus on it?',
          answer:
              'CASA = Current Account + Savings Account deposits divided by Total Deposits. Higher CASA means lower funding cost and stronger profitability for the bank.',
          proTip:
              'In HDFC interviews, mention how digital channels (PayZapp & NetBanking) help retain low-cost Savings customers.',
          quizQ: 'Which deposit pair forms a bank’s CASA ratio?',
          quizOptions: [
            'Current & Savings Accounts',
            'Credit & Auto Loans',
            'Fixed & Recurring Deposits',
          ],
          correctIdx: 0,
        ),
      'bp-2' => (
          term: 'What are the 4 Officially Valid Documents (OVDs) for KYC?',
          answer:
              'Passport, Driving Licence, Voter ID, and Proof of possession of Aadhaar (along with PAN for tax compliance).',
          proTip:
              'Always emphasize zero mis-selling and transparent fee disclosure — RBI compliance is a top priority.',
          quizQ: 'Which regulator mandates KYC & AML norms for HDFC Bank?',
          quizOptions: ['SEBI', 'Reserve Bank of India (RBI)', 'IRDAI'],
          correctIdx: 1,
        ),
      'bp-3' => (
          term: 'What is FOIR & ideal CIBIL score for retail loans?',
          answer:
              'FOIR (Fixed Obligation to Income Ratio) checks existing EMIs vs monthly income. A CIBIL score of 750+ indicates strong creditworthiness.',
          proTip:
              'Never pitch an insurance or mutual fund without first doing need-based customer profiling.',
          quizQ: 'What is generally considered a strong CIBIL score for loans?',
          quizOptions: ['550+', '750+', '400+'],
          correctIdx: 1,
        ),
      _ => (
          term: 'What do TAT & FCR mean in Branch Operations?',
          answer:
              'TAT = Turnaround Time to resolve a request. FCR = First-Contact Resolution — solving the customer’s issue accurately on the very first visit.',
          proTip:
              'Greet every walk-in customer warmly, listen without interrupting, and commit realistic timelines.',
          quizQ: 'What does FCR stand for in banking customer service?',
          quizOptions: [
            'Fixed Credit Rate',
            'First-Contact Resolution',
            'Fast Cash Receipt',
          ],
          correctIdx: 1,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final modules = widget.controller.bankPrepModules;
        final module = modules[_currentIndex];
        final extras = _lessonExtras(module.id);

        return Scaffold(
          appBar: AppBar(
            title: Text('Lesson ${_currentIndex + 1} of ${modules.length}'),
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E1B4B), Color(0xFF2563EB)],
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Real Embedded Video Lecture Player (Native Aspect Ratio + Auto-Hiding Controls)
              if ((module.videoUrl ?? '').trim().isNotEmpty)
                Builder(
                  builder: (context) {
                    final ctrl = _videoController;
                    final ar = (ctrl != null &&
                            _videoInitialized &&
                            ctrl.value.aspectRatio > 0)
                        ? ctrl.value.aspectRatio
                        : (16 / 9);
                    final playerHeight = ar < 1.0 ? 360.0 : 220.0;
                    final isPlaying =
                        ctrl != null && _videoInitialized && ctrl.value.isPlaying;
                    final controlsVisible = _showInlineControls || !isPlaying;

                    return ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        width: double.infinity,
                        height: playerHeight,
                        child: ColoredBox(
                          color: Colors.black,
                          child: _videoInitialized && ctrl != null
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // 1. Video frame at its true aspect ratio (never stretches portrait or landscape)
                                    Center(
                                      child: AspectRatio(
                                        aspectRatio: ar,
                                        child: VideoPlayer(ctrl),
                                      ),
                                    ),
                                    // 2. Full-box tap target: starts video if paused at 0:00, or toggles controls when playing
                                    Positioned.fill(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          if (!ctrl.value.isPlaying) {
                                            ctrl.play();
                                            setState(
                                              () => _showInlineControls = true,
                                            );
                                            _scheduleInlineAutoHide();
                                          } else {
                                            _toggleInlineControls();
                                          }
                                        },
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                    // 3. Auto-hiding YouTube-style overlay pinned cleanly to full box edges
                                    Positioned.fill(
                                      child: AnimatedOpacity(
                                        opacity: controlsVisible ? 1.0 : 0.0,
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        child: IgnorePointer(
                                          ignoring: !controlsVisible,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              // Subtle dim scrim that passes background taps through to toggle hide
                                              IgnorePointer(
                                                child: ColoredBox(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.25),
                                                ),
                                              ),
                                              // Center Play / Pause + Rewind / Forward buttons
                                              Center(
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.5,
                                                            ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: IconButton(
                                                        iconSize: 28,
                                                        color: Colors.white,
                                                        tooltip: 'Rewind 10s',
                                                        onPressed: () {
                                                          final pos =
                                                              ctrl
                                                                  .value
                                                                  .position -
                                                              const Duration(
                                                                seconds: 10,
                                                              );
                                                          ctrl.seekTo(
                                                            pos < Duration.zero
                                                                ? Duration.zero
                                                                : pos,
                                                          );
                                                          _scheduleInlineAutoHide();
                                                        },
                                                        icon: const Icon(
                                                          Icons
                                                              .replay_10_rounded,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 18),
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.68,
                                                            ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: IconButton(
                                                        iconSize: 42,
                                                        padding:
                                                            const EdgeInsets.all(
                                                              12,
                                                            ),
                                                        color: Colors.white,
                                                        tooltip: isPlaying
                                                            ? 'Pause'
                                                            : 'Play',
                                                        onPressed: () {
                                                          if (ctrl
                                                              .value
                                                              .isPlaying) {
                                                            ctrl.pause();
                                                            _inlineControlsTimer
                                                                ?.cancel();
                                                            setState(
                                                              () =>
                                                                  _showInlineControls =
                                                                      true,
                                                            );
                                                          } else {
                                                            ctrl.play();
                                                            setState(
                                                              () =>
                                                                  _showInlineControls =
                                                                      true,
                                                            );
                                                            _scheduleInlineAutoHide();
                                                          }
                                                        },
                                                        icon: Icon(
                                                          isPlaying
                                                              ? Icons
                                                                    .pause_rounded
                                                              : Icons
                                                                    .play_arrow_rounded,
                                                        ),
                                                      ),
                                                    ),
                                                    if (!(_skipLocked &&
                                                        !_videoWatchedFully)) ...[
                                                      const SizedBox(width: 18),
                                                      Container(
                                                        decoration:
                                                            BoxDecoration(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                    alpha: 0.5,
                                                                  ),
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                        child: IconButton(
                                                          iconSize: 28,
                                                          color: Colors.white,
                                                          tooltip:
                                                              'Forward 10s',
                                                          onPressed: () {
                                                            final dur = ctrl
                                                                .value
                                                                .duration;
                                                            final pos =
                                                                ctrl
                                                                    .value
                                                                    .position +
                                                                const Duration(
                                                                  seconds: 10,
                                                                );
                                                            ctrl.seekTo(
                                                              pos > dur
                                                                  ? dur
                                                                  : pos,
                                                            );
                                                            _scheduleInlineAutoHide();
                                                          },
                                                          icon: const Icon(
                                                            Icons
                                                                .forward_10_rounded,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              // Bottom bar pinned strictly to bottom of player box
                                              Positioned(
                                                left: 0,
                                                right: 0,
                                                bottom: 0,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        14,
                                                        16,
                                                        8,
                                                        8,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      colors: [
                                                        Colors.transparent,
                                                        Colors.black.withValues(
                                                          alpha: 0.84,
                                                        ),
                                                      ],
                                                      begin:
                                                          Alignment.topCenter,
                                                      end: Alignment
                                                          .bottomCenter,
                                                    ),
                                                  ),
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      VideoProgressIndicator(
                                                        ctrl,
                                                        allowScrubbing:
                                                            !(_skipLocked &&
                                                                !_videoWatchedFully),
                                                        colors:
                                                            const VideoProgressColors(
                                                              playedColor:
                                                                  Color(
                                                                    0xFF38BDF8,
                                                                  ),
                                                              bufferedColor:
                                                                  Colors
                                                                      .white30,
                                                              backgroundColor:
                                                                  Colors
                                                                      .white12,
                                                            ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Row(
                                                        children: [
                                                          Text(
                                                            '${_fmtDur(ctrl.value.position)} / ${_fmtDur(ctrl.value.duration)}',
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                          ),
                                                          const Spacer(),
                                                          IconButton(
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                            onPressed: () {
                                                              setState(() {
                                                                _videoMuted =
                                                                    !_videoMuted;
                                                                ctrl.setVolume(
                                                                  _videoMuted
                                                                      ? 0.0
                                                                      : 1.0,
                                                                );
                                                              });
                                                              _scheduleInlineAutoHide();
                                                            },
                                                            icon: Icon(
                                                              _videoMuted
                                                                  ? Icons
                                                                        .volume_off_rounded
                                                                  : Icons
                                                                        .volume_up_rounded,
                                                              color:
                                                                  Colors.white,
                                                              size: 20,
                                                            ),
                                                          ),
                                                          IconButton(
                                                            tooltip:
                                                                'Full Screen',
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                            onPressed: () async {
                                                              _inlineControlsTimer
                                                                  ?.cancel();
                                                              await Navigator.of(
                                                                context,
                                                              ).push(
                                                                MaterialPageRoute<
                                                                  void
                                                                >(
                                                                  builder: (_) =>
                                                                      _FullscreenVideoPlayerPage(
                                                                        controller:
                                                                            ctrl,
                                                                        title: module
                                                                            .title,
                                                                        skipLocked:
                                                                            _skipLocked &&
                                                                            !_videoWatchedFully,
                                                                      ),
                                                                ),
                                                              );
                                                              if (mounted) {
                                                                setState(() {
                                                                  _showInlineControls =
                                                                      true;
                                                                });
                                                                _scheduleInlineAutoHide();
                                                              }
                                                            },
                                                            icon: const Icon(
                                                              Icons
                                                                  .fullscreen_rounded,
                                                              color:
                                                                  Colors.white,
                                                              size: 22,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: _videoError != null
                                        ? Text(
                                            _videoError!,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12.5,
                                            ),
                                          )
                                        : const Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              CircularProgressIndicator(
                                                color: Color(0xFF38BDF8),
                                              ),
                                              SizedBox(height: 10),
                                              Text(
                                                'Loading Banking Video Lecture...',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 14),

              // Lesson Info + PDF Notes & Audio Briefing Bar
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'DAY ${module.dayNumber} • ${module.durationLabel}',
                              style: const TextStyle(
                                color: AppColors.accentBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (module.isCompleted)
                            const Icon(
                              Icons.verified_rounded,
                              color: AppColors.success,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        module.title,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        module.summary,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if ((module.pdfUrl ?? '').trim().isNotEmpty ||
                              !widget.controller.isLiveMode) ...[
                            Expanded(
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => _openPdfStudySheet(module),
                                icon: const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  color: AppColors.danger,
                                  size: 17,
                                ),
                                label: const Text(
                                  'PDF Notes',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => _toggleAudioBrief(module),
                              icon: Icon(
                                _isPlayingAudio
                                    ? Icons.stop_rounded
                                    : Icons.headphones_rounded,
                                size: 17,
                              ),
                              label: Text(
                                _isPlayingAudio ? 'Stop Audio' : 'Audio Brief',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Bottom Action Button: Watch Full Video -> Open Dedicated Quiz Page -> Move to Next Lesson Video
              Builder(
                builder: (context) {
                  final List<QuizQuestion> activeQuestions =
                      module.allDemoQuestions.isNotEmpty
                          ? module.allDemoQuestions
                          : (!widget.controller.isLiveMode
                              ? [
                                  QuizQuestion(
                                    id: 'offline-${module.id}',
                                    question: extras.quizQ,
                                    options: extras.quizOptions,
                                    correctIndex: extras.correctIdx,
                                  ),
                                ]
                              : const <QuizQuestion>[]);

                  final bool hasLessonVideo =
                      (module.videoUrl ?? '').trim().isNotEmpty &&
                          _videoInitialized;
                  final bool videoGatePassed = module.isCompleted ||
                      !hasLessonVideo ||
                      _videoWatchedFully ||
                      widget.controller.isBankPrepVideoWatched(module.id);
                  final bool hasNextLesson =
                      _currentIndex < modules.length - 1;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!videoGatePassed)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.accentBlue.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.ondemand_video_rounded,
                                size: 20,
                                color: AppColors.accentBlue,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  activeQuestions.isNotEmpty
                                      ? 'Watch the full video to unlock the Lesson Quiz (${activeQuestions.length} ${activeQuestions.length == 1 ? 'Question' : 'Questions'}) & Next Lesson.'
                                      : 'Watch the full video to unlock the Next Lesson.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: !videoGatePassed
                                ? const Color(0xFF94A3B8)
                                : module.isCompleted
                                    ? AppColors.success
                                    : AppColors.accentBlue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            if (!videoGatePassed) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please watch the full lesson video first to unlock the quiz & next lesson.',
                                  ),
                                  backgroundColor: AppColors.danger,
                                ),
                              );
                              return;
                            }

                            _tts.stop();
                            _videoController?.pause();

                            if (activeQuestions.isNotEmpty) {
                              final passed = await Navigator.of(context)
                                  .push<bool>(
                                MaterialPageRoute<bool>(
                                  builder: (_) => _LessonQuizScreen(
                                    lessonNumber: _currentIndex + 1,
                                    totalLessons: modules.length,
                                    lessonTitle: module.title,
                                    questions: activeQuestions,
                                    hasNextLesson: hasNextLesson,
                                  ),
                                ),
                              );
                              if (passed == true && mounted) {
                                _advanceToNextLessonOrFinish(module, modules);
                              }
                            } else {
                              _advanceToNextLessonOrFinish(module, modules);
                            }
                          },
                          icon: Icon(
                            !videoGatePassed
                                ? Icons.lock_outline_rounded
                                : activeQuestions.isNotEmpty
                                    ? Icons.quiz_rounded
                                    : hasNextLesson
                                        ? Icons.arrow_forward_rounded
                                        : Icons.check_circle_rounded,
                          ),
                          label: Text(
                            !videoGatePassed
                                ? (activeQuestions.isNotEmpty
                                    ? 'Watch Full Video to Start Quiz (${activeQuestions.length} Q)'
                                    : 'Watch Full Video to Continue')
                                : activeQuestions.isNotEmpty
                                    ? (module.isCompleted
                                        ? 'Review Quiz (${activeQuestions.length} Q) & ${hasNextLesson ? 'Next Lesson →' : 'Finish'}'
                                        : 'Answer Lesson Questions (${activeQuestions.length}) →')
                                    : (hasNextLesson
                                        ? 'Complete & Next Lesson →'
                                        : 'Complete Course'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      if (module.isCompleted && hasNextLesson) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () =>
                              _advanceToNextLessonOrFinish(module, modules),
                          icon: const Icon(Icons.skip_next_rounded),
                          label: Text(
                            'Go to Next Video (Lesson ${_currentIndex + 2} of ${modules.length})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}

class _LessonQuizScreen extends StatefulWidget {
  const _LessonQuizScreen({
    required this.lessonNumber,
    required this.totalLessons,
    required this.lessonTitle,
    required this.questions,
    required this.hasNextLesson,
  });

  final int lessonNumber;
  final int totalLessons;
  final String lessonTitle;
  final List<QuizQuestion> questions;
  final bool hasNextLesson;

  @override
  State<_LessonQuizScreen> createState() => _LessonQuizScreenState();
}

class _LessonQuizScreenState extends State<_LessonQuizScreen> {
  final Map<int, int> _selectedAnswers = <int, int>{};

  @override
  Widget build(BuildContext context) {
    final questions = widget.questions;
    int correctCount = 0;
    bool hasAnyWrong = false;
    for (var qi = 0; qi < questions.length; qi++) {
      final picked = _selectedAnswers[qi];
      if (picked != null) {
        if (picked == questions[qi].correctIndex) {
          correctCount++;
        } else {
          hasAnyWrong = true;
        }
      }
    }
    final bool allCorrect =
        questions.isNotEmpty && correctCount == questions.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Lesson ${widget.lessonNumber} Quiz (${questions.length} ${questions.length == 1 ? 'Question' : 'Questions'})',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0B193D), Color(0xFF1D4ED8)],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Top progress summary bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.lessonTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (allCorrect
                                ? AppColors.success
                                : AppColors.accentBlue)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$correctCount / ${questions.length} Correct',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: allCorrect
                              ? AppColors.success
                              : AppColors.accentBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: questions.isEmpty
                        ? 1.0
                        : correctCount / questions.length,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      allCorrect ? AppColors.success : AppColors.accentBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable question cards
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: questions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, qIdx) {
                final qItem = questions[qIdx];
                final pickedOpt = _selectedAnswers[qIdx];
                final qPassed = pickedOpt == qItem.correctIndex;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: qPassed
                          ? AppColors.success.withValues(alpha: 0.5)
                          : AppColors.border,
                      width: qPassed ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentBlue.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'QUESTION ${qIdx + 1} OF ${questions.length}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accentBlue,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (pickedOpt != null)
                            Icon(
                              qPassed
                                  ? Icons.check_circle_rounded
                                  : Icons.error_rounded,
                              size: 19,
                              color: qPassed
                                  ? AppColors.success
                                  : AppColors.danger,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        qItem.question,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...List.generate(qItem.options.length, (optIdx) {
                        final isPicked = pickedOpt == optIdx;
                        final isCorrect = optIdx == qItem.correctIndex;
                        Color border = AppColors.border;
                        Color bg = AppColors.surfaceBg;
                        if (isPicked) {
                          border = isCorrect
                              ? AppColors.success
                              : AppColors.danger;
                          bg = border.withValues(alpha: 0.11);
                        }
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: optIdx < qItem.options.length - 1 ? 8 : 0,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(
                              () => _selectedAnswers[qIdx] = optIdx,
                            ),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: border, width: 1.4),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isPicked
                                          ? border
                                          : Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isPicked
                                            ? border
                                            : AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      String.fromCharCode(65 + optIdx),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: isPicked
                                            ? Colors.white
                                            : AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      qItem.options[optIdx],
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  if (isPicked)
                                    Icon(
                                      isCorrect
                                          ? Icons.check_circle_rounded
                                          : Icons.cancel_rounded,
                                      color: border,
                                      size: 19,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              },
            ),
          ),

          // Sticky bottom Submit & Next Lesson bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasAnyWrong && !allCorrect)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Incorrect option selected in red — choose the correct answer for every question to unlock Next Lesson.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: allCorrect
                            ? AppColors.success
                            : const Color(0xFF94A3B8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        if (!allCorrect) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Please answer all ${questions.length} questions correctly ($correctCount/${questions.length} done).',
                              ),
                              backgroundColor: AppColors.danger,
                            ),
                          );
                          return;
                        }
                        Navigator.of(context).pop(true);
                      },
                      icon: Icon(
                        !allCorrect
                            ? Icons.lock_outline_rounded
                            : widget.hasNextLesson
                                ? Icons.arrow_forward_rounded
                                : Icons.check_circle_rounded,
                      ),
                      label: Text(
                        !allCorrect
                            ? 'Answer All ${questions.length} Questions Correctly ($correctCount/${questions.length})'
                            : widget.hasNextLesson
                                ? 'Complete & Move to Next Video (Lesson ${widget.lessonNumber + 1}) →'
                                : 'Complete Lesson & Finish Course ✓',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PdfDocumentViewerScreen extends StatefulWidget {
  const _PdfDocumentViewerScreen({
    required this.module,
    required this.bankName,
  });

  final StudyModule module;
  final String bankName;

  @override
  State<_PdfDocumentViewerScreen> createState() =>
      _PdfDocumentViewerScreenState();
}

class _PdfDocumentViewerScreenState extends State<_PdfDocumentViewerScreen> {
  double _fontScale = 1.0;
  bool _isDownloading = false;
  Uint8List? _realPdfBytes;
  bool _loadingRealPdf = false;
  String? _realPdfError;

  bool get _hasRealPdfUrl =>
      widget.module.pdfUrl != null && widget.module.pdfUrl!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_hasRealPdfUrl) {
      _fetchRealPdfBytes();
    }
  }

  Future<void> _fetchRealPdfBytes() async {
    setState(() {
      _loadingRealPdf = true;
      _realPdfError = null;
    });
    try {
      final res = await http
          .get(Uri.parse(widget.module.pdfUrl!.trim()))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          res.bodyBytes.isNotEmpty) {
        if (mounted) {
          setState(() {
            _realPdfBytes = res.bodyBytes;
            _loadingRealPdf = false;
          });
        }
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingRealPdf = false;
          _realPdfError = 'Unable to preview PDF inline ($e). Tap Open PDF below.';
        });
      }
    }
  }

  Future<void> _downloadPdf() async {
    setState(() => _isDownloading = true);
    try {
      await FicPdfHelper.downloadStudyGuidePdf(
        module: widget.module,
        bankName: widget.bankName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'PDF ready: ${widget.module.pdfTitle ?? '${widget.module.title}.pdf'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not download PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fileName =
        widget.module.pdfTitle ?? '${widget.module.title.replaceAll(' ', '_')}.pdf';
    final hasRealPdfUrl =
        widget.module.pdfUrl != null && widget.module.pdfUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFCBD5E1),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              fileName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            Text(
              'PDF Study Guide • Day ${widget.module.dayNumber}',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Zoom Out',
            onPressed: _fontScale > 0.85
                ? () => setState(() => _fontScale -= 0.1)
                : null,
            icon: const Icon(Icons.zoom_out_rounded),
          ),
          IconButton(
            tooltip: 'Zoom In',
            onPressed: _fontScale < 1.35
                ? () => setState(() => _fontScale += 0.1)
                : null,
            icon: const Icon(Icons.zoom_in_rounded),
          ),
          IconButton(
            tooltip: 'Download PDF',
            onPressed: _isDownloading ? null : _downloadPdf,
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              if (hasRealPdfUrl) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        FicPdfHelper.openExternalPdf(widget.module.pdfUrl!),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Open PDF'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _isDownloading ? null : _downloadPdf,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(
                    _isDownloading ? 'Preparing PDF...' : 'Download PDF File',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: hasRealPdfUrl
          ? _loadingRealPdf
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text(
                        'Loading uploaded PDF Study Notes...',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                )
              : _realPdfBytes != null
                  ? PdfPreview(
                      build: (_) async => _realPdfBytes!,
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      canDebug: false,
                      allowPrinting: true,
                      allowSharing: true,
                      pdfFileName: fileName,
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 48,
                              color: AppColors.danger,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _realPdfError ?? 'Tap below to open your PDF document.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.navy),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () =>
                                  FicPdfHelper.openExternalPdf(widget.module.pdfUrl!),
                              icon: const Icon(Icons.open_in_new_rounded),
                              label: const Text('Open PDF Document'),
                            ),
                          ],
                        ),
                      ),
                    )
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // A4-Style Document Page 1
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppColors.danger,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'FIC BANKING ACADEMY • ${widget.bankName.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.royalBlue,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const Text(
                      'Page 1 / 1',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, thickness: 1.2),
                Text(
                  widget.module.title,
                  style: TextStyle(
                    fontSize: 20 * _fontScale,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Day ${widget.module.dayNumber} Preparation Module • Estimated Study Time: ${widget.module.durationLabel}',
                  style: TextStyle(
                    fontSize: 12 * _fontScale,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '1. Module Overview',
                  style: TextStyle(
                    fontSize: 15 * _fontScale,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.module.summary,
                  style: TextStyle(
                    fontSize: 13.5 * _fontScale,
                    height: 1.6,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  '2. Key Exam & Interview Takeaways',
                  style: TextStyle(
                    fontSize: 15 * _fontScale,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 10),
                ...List.generate(
                  widget.module.keyPoints.length,
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ',
                          style: TextStyle(
                            fontSize: 13.5 * _fontScale,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accentBlue,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            widget.module.keyPoints[i],
                            style: TextStyle(
                              fontSize: 13.5 * _fontScale,
                              height: 1.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'Assessment Note: Master all points in this guide before attempting Stage 2 (Bank Assessment Test — 70% pass mark).',
                    style: TextStyle(
                      fontSize: 12.5 * _fontScale,
                      fontWeight: FontWeight.w600,
                      color: AppColors.royalBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FullscreenVideoPlayerPage extends StatefulWidget {
  const _FullscreenVideoPlayerPage({
    required this.controller,
    required this.title,
    this.skipLocked = true,
  });

  final VideoPlayerController controller;
  final String title;
  final bool skipLocked;

  @override
  State<_FullscreenVideoPlayerPage> createState() =>
      _FullscreenVideoPlayerPageState();
}

class _FullscreenVideoPlayerPageState
    extends State<_FullscreenVideoPlayerPage> {
  bool _showControls = true;
  late bool _isLandscape;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    // Auto-match orientation to the video itself (portrait 9:16 stays upright, landscape 16:9 rotates wide)!
    final ar = widget.controller.value.aspectRatio;
    _isLandscape = ar >= 1.0;
    widget.controller.addListener(_onTick);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _applyOrientation();
    _scheduleAutoHide();
  }

  void _applyOrientation() {
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);
    _applyOrientation();
    _scheduleAutoHide();
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    if (widget.controller.value.isPlaying) {
      _hideTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && widget.controller.value.isPlaying) {
          setState(() => _showControls = false);
        }
      });
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleAutoHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.controller.removeListener(_onTick);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _seekRelative(int seconds) {
    final pos = widget.controller.value.position + Duration(seconds: seconds);
    final dur = widget.controller.value.duration;
    if (pos < Duration.zero) {
      widget.controller.seekTo(Duration.zero);
    } else if (pos > dur) {
      widget.controller.seekTo(dur);
    } else {
      widget.controller.seekTo(pos);
    }
    _scheduleAutoHide();
  }

  @override
  Widget build(BuildContext context) {
    final val = widget.controller.value;
    final muted = val.volume == 0.0;
    final visible = _showControls || !val.isPlaying;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: val.aspectRatio > 0 ? val.aspectRatio : (16 / 9),
                child: VideoPlayer(widget.controller),
              ),
            ),
            AnimatedOpacity(
              opacity: visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(
                ignoring: !visible,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Subtle backdrop dim when controls are visible
                    Container(color: Colors.black.withValues(alpha: 0.25)),
                    // Top bar with Back + Title + Rotate Screen button
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.78),
                              Colors.transparent,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: SafeArea(
                          bottom: false,
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  widget.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Rotate Screen',
                                onPressed: _toggleOrientation,
                                icon: const Icon(
                                  Icons.screen_rotation_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Center Play/Pause + Rewind/Forward
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            iconSize: 36,
                            color: Colors.white,
                            onPressed: () => _seekRelative(-10),
                            icon: const Icon(Icons.replay_10_rounded),
                          ),
                          const SizedBox(width: 24),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              iconSize: 48,
                              color: Colors.white,
                              onPressed: () {
                                if (val.isPlaying) {
                                  widget.controller.pause();
                                  _hideTimer?.cancel();
                                  setState(() => _showControls = true);
                                } else {
                                  widget.controller.play();
                                  setState(() => _showControls = true);
                                  _scheduleAutoHide();
                                }
                              },
                              icon: Icon(
                                val.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                            ),
                          ),
                          if (!widget.skipLocked) ...[
                            const SizedBox(width: 24),
                            IconButton(
                              iconSize: 36,
                              color: Colors.white,
                              onPressed: () => _seekRelative(10),
                              icon: const Icon(Icons.forward_10_rounded),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Bottom seek bar + Rotate + Exit Fullscreen
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.82),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VideoProgressIndicator(
                                widget.controller,
                                allowScrubbing: !widget.skipLocked,
                                colors: const VideoProgressColors(
                                  playedColor: Color(0xFF38BDF8),
                                  bufferedColor: Colors.white30,
                                  backgroundColor: Colors.white12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(
                                    '${_fmt(val.position)} / ${_fmt(val.duration)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Rotate Portrait / Landscape',
                                    onPressed: _toggleOrientation,
                                    icon: const Icon(
                                      Icons.screen_rotation_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      widget.controller.setVolume(
                                        muted ? 1.0 : 0.0,
                                      );
                                      _scheduleAutoHide();
                                    },
                                    icon: Icon(
                                      muted
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Exit Full Screen',
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    icon: const Icon(
                                      Icons.fullscreen_exit_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
