import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../grooming/grooming_screen.dart';
import '../../mock_interview/mock_interview_screen.dart';
import '../../self_intro/self_intro_screen.dart';

class InterviewsHubTab extends StatelessWidget {
  const InterviewsHubTab({super.key, required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final bankName = controller.candidate?.bank.name ?? 'HDFC Bank';
    final mock = controller.mockInterviewResult;
    final mockUnlocked = controller.isStageUnlocked(TrainingStage.mockInterview);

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
                          'Live Video Call • Neural Voice • Strict Ollama HR Analysis',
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
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      mockUnlocked ? AppColors.success : Colors.white24,
                ),
                onPressed: mockUnlocked
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MockInterviewScreen(controller: controller),
                          ),
                        )
                    : () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Pass Bank Assessment & Self Intro to unlock AI Mock Interview.',
                            ),
                          ),
                        );
                      },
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
            ],
          ),
        ),
        const SizedBox(height: 18),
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
                      'No AI Mock Interview completed yet. Attend your live video session to receive real-time Question-by-Question HR analysis.',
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
                      : 'Upload formal dress-code video to S3',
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
