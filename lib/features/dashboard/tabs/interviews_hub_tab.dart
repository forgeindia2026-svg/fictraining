import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../grooming/grooming_screen.dart';
import '../../mock_interview/mock_interview_screen.dart';
import '../../self_intro/self_intro_screen.dart';

class InterviewsHubTab extends StatefulWidget {
  const InterviewsHubTab({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<InterviewsHubTab> createState() => _InterviewsHubTabState();
}

class _InterviewsHubTabState extends State<InterviewsHubTab> {
  final Set<int> _expandedIndices = <int>{};
  bool _loadingQuestions = false;

  TrainingController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _syncLiveQuestions();
  }

  Future<void> _syncLiveQuestions() async {
    if (!controller.isLiveMode) return;
    setState(() => _loadingQuestions = true);
    try {
      await controller.loadAiInterviewQuestions();
    } finally {
      if (mounted) {
        setState(() => _loadingQuestions = false);
      }
    }
  }

  void _toggleExpandAll(int count) {
    setState(() {
      if (_expandedIndices.length >= count) {
        _expandedIndices.clear();
      } else {
        _expandedIndices
          ..clear()
          ..addAll(List.generate(count, (i) => i));
      }
    });
  }

  void _openMockInterview(BuildContext context) {
    final mockUnlocked = controller.isStageUnlocked(
      TrainingStage.mockInterview,
    );
    if (!mockUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pass Bank Assessment & Self Intro to unlock AI Mock Interview.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MockInterviewScreen(controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bankName = controller.candidate?.bank.name ?? 'HDFC Bank';
    final mock = controller.mockInterviewResult;
    final mockUnlocked = controller.isStageUnlocked(
      TrainingStage.mockInterview,
    );
    final qaList = controller.interviewPrepQuestions;
    final allExpanded =
        qaList.isNotEmpty && _expandedIndices.length >= qaList.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0B1120), AppColors.navy],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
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
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$bankName AI Interview Center',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Live Video Call • Neural Voice • ${qaList.length} Prep Q&As',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        mockUnlocked ? AppColors.success : Colors.white24,
                  ),
                  onPressed: () => _openMockInterview(context),
                  icon: Icon(
                    mockUnlocked
                        ? Icons.video_call_rounded
                        : Icons.lock_outline_rounded,
                  ),
                  label: Text(
                    mockUnlocked
                        ? (mock != null
                            ? 'Retake Live AI Video Interview'
                            : 'Start Live AI Video Interview')
                        : 'Complete Self-Intro to Unlock',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Interview Questions & Model Answers Preparation Bank
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Interview Q&A Preparation (${qaList.length})',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Prepare these questions & model answers before your Live AI Interview.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (_loadingQuestions)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (qaList.isNotEmpty)
              TextButton(
                onPressed: () => _toggleExpandAll(qaList.length),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.accentBlue,
                ),
                child: Text(
                  allExpanded ? 'Collapse All' : 'Show All Answers',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(qaList.length, (idx) {
          final item = qaList[idx];
          final isExpanded = _expandedIndices.contains(idx);
          final hasAnswer = (item.sampleAnswer ?? '').trim().isNotEmpty;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedIndices.remove(idx);
                    } else {
                      _expandedIndices.add(idx);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isExpanded
                          ? AppColors.accentBlue.withValues(alpha: 0.4)
                          : AppColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentBlue.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Q${idx + 1}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accentBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.category.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.question,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                      if (isExpanded) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: hasAnswer
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: hasAnswer
                                  ? const Color(0xFFBBF7D0)
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    hasAnswer
                                        ? Icons.lightbulb_outline_rounded
                                        : Icons.info_outline_rounded,
                                    size: 15,
                                    color: hasAnswer
                                        ? const Color(0xFF15803D)
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    hasAnswer
                                        ? 'Sample Preparation Answer'
                                        : 'Answer Tip',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: hasAnswer
                                          ? const Color(0xFF15803D)
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                hasAnswer
                                    ? item.sampleAnswer!
                                    : 'Practice answering clearly in 30–60 seconds with polite confidence and banking examples.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: hasAnswer
                                      ? const Color(0xFF14532D)
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),

        const SizedBox(height: 14),
        const Text(
          'Latest AI Interview Evaluation',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        if (mock == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    Icons.analytics_outlined,
                    color: AppColors.textSecondary,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'No AI Mock Interview completed yet. Prepare the Q&As above and attend your live video session for instant HR evaluation.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        mock.passed
                            ? Icons.verified_rounded
                            : Icons.cancel_rounded,
                        color:
                            mock.passed ? AppColors.success : AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          mock.passed
                              ? 'Passed • ${mock.overallScore.toStringAsFixed(1)}%'
                              : 'Retry Required • ${mock.overallScore.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: mock.passed
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MockInterviewScreen(controller: controller),
                          ),
                        ),
                        child: const Text('Full Report'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _BarMetric(
                    label: 'Communication',
                    score: mock.communicationScore,
                  ),
                  _BarMetric(
                    label: 'Banking Domain',
                    score: mock.domainScore,
                  ),
                  _BarMetric(
                    label: 'Confidence',
                    score: mock.confidenceScore,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    mock.feedback,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        const Text(
          'Interview Preparation Tools',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE0ECFF),
                  child: Icon(
                    Icons.record_voice_over_rounded,
                    color: AppColors.accentBlue,
                  ),
                ),
                title: const Text(
                  'Self-Introduction Script',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  controller.isSelfIntroComplete
                      ? 'Saved & ready for interview'
                      : 'Draft your 60-second banking pitch',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  if (!controller.isStageUnlocked(TrainingStage.selfIntro)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Pass Bank Assessment to unlock.'),
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SelfIntroScreen(controller: controller),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFEF3C7),
                  child: Icon(
                    Icons.videocam_rounded,
                    color: AppColors.warning,
                  ),
                ),
                title: const Text(
                  'Grooming & Dress Code Video',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  controller.isGroomingApproved
                      ? 'Approved by Admin (${controller.groomingSubmission.score?.toStringAsFixed(0)}%)'
                      : 'Upload formal dress-code video',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  if (!controller.isStageUnlocked(TrainingStage.grooming)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Pass AI Mock Interview to unlock.'),
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GroomingScreen(controller: controller),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _BarMetric extends StatelessWidget {
  const _BarMetric({required this.label, required this.score});

  final String label;
  final double score;

  @override
  Widget build(BuildContext context) {
    final color = score >= 70
        ? AppColors.success
        : score >= 50
            ? AppColors.warning
            : AppColors.danger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 12.5)),
              Text(
                '${score.toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (score / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
