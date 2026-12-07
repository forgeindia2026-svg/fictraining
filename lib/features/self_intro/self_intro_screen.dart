import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

class SelfIntroScreen extends StatefulWidget {
  const SelfIntroScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<SelfIntroScreen> createState() => _SelfIntroScreenState();
}

class _SelfIntroScreenState extends State<SelfIntroScreen> {
  late final TextEditingController _scriptController;
  VideoPlayerController? _videoController;
  bool _videoReady = false;
  String? _videoError;

  @override
  void initState() {
    super.initState();
    final candidate = widget.controller.candidate!;
    final existing = widget.controller.selfIntroScript;
    _scriptController = TextEditingController(
      text: existing.isNotEmpty
          ? existing
          : 'Good morning! My name is ${candidate.fullName}. I am a commerce graduate with strong communication and analytical skills. I am passionate about retail banking, customer relationship management, and ethical financial advisory, which is why I am eager to begin my banking career with ${candidate.bank.name}.',
    );
    _initTrainerVideo();
  }

  Future<void> _initTrainerVideo() async {
    final guides = widget.controller.selfIntroGuides;
    final videoGuide = guides.cast<StudyModule?>().firstWhere(
          (g) => g?.videoUrl != null && g!.videoUrl!.isNotEmpty,
          orElse: () => null,
        );
    if (videoGuide?.videoUrl == null) return;

    try {
      final ctrl =
          VideoPlayerController.networkUrl(Uri.parse(videoGuide!.videoUrl!));
      await ctrl.initialize();
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _videoController = ctrl;
        _videoReady = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _videoError = 'Could not load trainer demo video on this platform.';
        });
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _scriptController.dispose();
    super.dispose();
  }

  void _save() {
    final text = _scriptController.text.trim();
    if (text.length < 40) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please write at least 40 characters for a strong banking self-introduction.',
          ),
        ),
      );
      return;
    }
    widget.controller.saveSelfIntro(text);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Self Introduction saved! Stage 4 (AI Mock Interview) unlocked.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final guides = widget.controller.selfIntroGuides;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Self Introduction Studio'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF1D4ED8)],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Admin-Uploaded Trainer Self-Introduction Guide (Video / PDF)
          if (guides.isNotEmpty) ...[
            const Text(
              'Trainer Demo — How to Introduce Yourself',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 10),
            if (_videoReady && _videoController != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  color: const Color(0xFF0B1120),
                  child: Column(
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            VideoPlayer(_videoController!),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (_videoController!.value.isPlaying) {
                                    _videoController!.pause();
                                  } else {
                                    _videoController!.play();
                                  }
                                });
                              },
                              child: AnimatedOpacity(
                                opacity: _videoController!.value.isPlaying
                                    ? 0.0
                                    : 1.0,
                                duration: const Duration(milliseconds: 200),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 40,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: VideoProgressIndicator(
                          _videoController!,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: Color(0xFF38BDF8),
                            bufferedColor: Colors.white24,
                            backgroundColor: Colors.white12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_videoError != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _videoError!,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            ...guides.map(
              (g) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.accentBlue.withValues(alpha: 0.12),
                      child: Icon(
                        g.videoUrl != null
                            ? Icons.play_circle_filled_rounded
                            : Icons.picture_as_pdf_rounded,
                        color: g.videoUrl != null
                            ? AppColors.accentBlue
                            : AppColors.danger,
                      ),
                    ),
                    title: Text(
                      g.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      'Admin Uploaded • ${g.durationLabel}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ] else
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.accentBlue.withValues(alpha: 0.25),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.video_library_rounded, color: AppColors.accentBlue),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tip: Admin can upload a "Self Introduction Guide" demo video or PDF from the Admin Website — it will appear right here automatically!',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.navy,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    '4-Part Banking Introduction Framework',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '1. Greeting & Name\n'
                    '2. Education & Key Strengths (communication, sales, compliance)\n'
                    '3. Why Retail Banking & Customer Service\n'
                    '4. Why HDFC Bank & Your Career Goal',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Your Self-Introduction Script',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _scriptController,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Draft your 45–60 second self-introduction here...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Save & Unlock AI Mock Interview'),
          ),
        ],
      ),
    );
  }
}
