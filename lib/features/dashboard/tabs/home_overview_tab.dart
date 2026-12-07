import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../assessment/assessment_screen.dart';
import '../../bank_prep/bank_prep_screen.dart';
import '../../certificate/certificate_screen.dart';
import '../../grooming/grooming_screen.dart';
import '../../mock_interview/mock_interview_screen.dart';
import '../../nism/nism_screen.dart';
import '../../self_intro/self_intro_screen.dart';

class HomeOverviewTab extends StatelessWidget {
  const HomeOverviewTab({
    super.key,
    required this.controller,
    required this.onSwitchTab,
  });

  final TrainingController controller;
  final void Function(int tabIndex) onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;
    final nextStage = _nextActiveStage();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Vibrant FinTech Hero Card with Decorative Glass Orbs
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1E1B4B),
                Color(0xFF3730A3),
                Color(0xFF2563EB),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.32),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned(
                  top: -36,
                  right: -28,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -44,
                  left: -24,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFA855F7).withValues(alpha: 0.18),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFFF59E0B)],
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 23,
                              backgroundColor: const Color(0xFF1E1B4B),
                              child: Text(
                                candidate.fullName.isNotEmpty
                                    ? candidate.fullName[0].toUpperCase()
                                    : 'F',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back,',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  candidate.fullName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isReady
                                    ? [
                                        const Color(0xFF10B981),
                                        const Color(0xFF059669),
                                      ]
                                    : [
                                        const Color(0xFFF59E0B),
                                        const Color(0xFFEA580C),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            child: Text(
                              isReady ? 'INTERVIEW READY' : 'IN TRAINING',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.account_balance_rounded,
                                color: Color(0xFFFDE68A),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${candidate.bank.name} Recruitment Track',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    candidate.bank.roleTitle,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Overall Completion (${controller.completedStagesCount}/${TrainingStage.values.length} Stages)',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${(controller.overallProgressFraction * 100).round()}%',
                            style: const TextStyle(
                              color: Color(0xFF67E8F9),
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: controller.overallProgressFraction,
                          minHeight: 9,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF22D3EE),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Vibrant Gradient "Continue Training" Action Banner
        const Text(
          'Continue Training',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  _stageIcon(nextStage),
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'NEXT STEP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _stageTitle(nextStage),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _stageHint(nextStage),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.navy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openStage(context, nextStage),
                child: const Text(
                  'Start',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Colorful Pastel-Gradient 2x2 Readiness Scorecard Grid
        const Text(
          'Readiness Scorecard',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.48,
          children: [
            _KpiTile(
              icon: Icons.quiz_rounded,
              accent: const Color(0xFF2563EB),
              bgStart: const Color(0xFFEFF6FF),
              bgEnd: const Color(0xFFDBEAFE),
              label: 'Assessment Best',
              value: controller.bestAssessmentScore != null
                  ? '${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
                  : 'Pending',
            ),
            _KpiTile(
              icon: Icons.psychology_rounded,
              accent: const Color(0xFF059669),
              bgStart: const Color(0xFFECFDF5),
              bgEnd: const Color(0xFFD1FAE5),
              label: 'AI Mock Score',
              value: controller.mockInterviewResult != null
                  ? '${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                  : 'Pending',
            ),
            _KpiTile(
              icon: Icons.videocam_rounded,
              accent: const Color(0xFFD97706),
              bgStart: const Color(0xFFFFFBEB),
              bgEnd: const Color(0xFFFEF3C7),
              label: 'Grooming Video',
              value: _shortReview(
                controller.groomingSubmission.status,
                controller.groomingSubmission.score,
              ),
            ),
            _KpiTile(
              icon: Icons.verified_user_rounded,
              accent: const Color(0xFF7C3AED),
              bgStart: const Color(0xFFF5F3FF),
              bgEnd: const Color(0xFFEDE9FE),
              label: 'NISM Result',
              value: _shortReview(
                controller.nismSubmission.status,
                controller.nismSubmission.verifiedScore,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Quick Access Vibrant Shortcut Tiles
        const Text(
          'Quick Access',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.menu_book_rounded,
                colors: const [Color(0xFF0D9488), Color(0xFF0891B2)],
                title: 'Study Library',
                subtitle: 'Bank & NISM notes',
                onTap: () => onSwitchTab(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.video_call_rounded,
                colors: const [Color(0xFF7C3AED), Color(0xFFDB2777)],
                title: 'AI Interview',
                subtitle: 'Live Voice & Cam',
                onTap: () => onSwitchTab(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  TrainingStage _nextActiveStage() {
    for (final stage in TrainingStage.values) {
      if (controller.isStageUnlocked(stage) &&
          !controller.isStageCompleted(stage)) {
        return stage;
      }
    }
    return TrainingStage.certificate;
  }

  IconData _stageIcon(TrainingStage s) => switch (s) {
        TrainingStage.bankPrep => Icons.menu_book_rounded,
        TrainingStage.assessment => Icons.quiz_rounded,
        TrainingStage.selfIntro => Icons.record_voice_over_rounded,
        TrainingStage.mockInterview => Icons.video_call_rounded,
        TrainingStage.grooming => Icons.videocam_rounded,
        TrainingStage.nism => Icons.verified_user_rounded,
        TrainingStage.certificate => Icons.workspace_premium_rounded,
      };

  String _stageTitle(TrainingStage s) => switch (s) {
        TrainingStage.bankPrep => 'Day 1–2 Bank Preparation',
        TrainingStage.assessment => 'Bank Assessment Test',
        TrainingStage.selfIntro => 'Self Introduction Studio',
        TrainingStage.mockInterview => 'Live AI Video Mock Interview',
        TrainingStage.grooming => 'Grooming & Dress Code Video',
        TrainingStage.nism => 'NISM Study & Exam Verification',
        TrainingStage.certificate => 'View FIC Completion Certificate',
      };

  String _stageHint(TrainingStage s) => switch (s) {
        TrainingStage.bankPrep => 'Finish Day 1 & Day 2 HDFC modules',
        TrainingStage.assessment => 'Score ≥ 70% to unlock next stage',
        TrainingStage.selfIntro => 'Prepare your 60s banking pitch',
        TrainingStage.mockInterview => 'Speak live with Priya AI HR Panel',
        TrainingStage.grooming => 'Upload formal dress-code clip to S3',
        TrainingStage.nism => 'Upload NISM scorecard for Admin check',
        TrainingStage.certificate => 'Download verified Interview Ready PDF',
      };

  String _shortReview(ReviewStatus status, double? score) {
    switch (status) {
      case ReviewStatus.notSubmitted:
        return 'Not Sent';
      case ReviewStatus.pending:
        return 'In Review';
      case ReviewStatus.approved:
        return score != null ? '${score.toStringAsFixed(0)}%' : 'Approved';
      case ReviewStatus.rejected:
        return 'Retry';
    }
  }

  void _openStage(BuildContext context, TrainingStage stage) {
    final Widget screen = switch (stage) {
      TrainingStage.bankPrep => BankPrepScreen(controller: controller),
      TrainingStage.assessment => AssessmentScreen(controller: controller),
      TrainingStage.selfIntro => SelfIntroScreen(controller: controller),
      TrainingStage.mockInterview =>
        MockInterviewScreen(controller: controller),
      TrainingStage.grooming => GroomingScreen(controller: controller),
      TrainingStage.nism => NismScreen(controller: controller),
      TrainingStage.certificate => CertificateScreen(controller: controller),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.accent,
    required this.bgStart,
    required this.bgEnd,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color accent;
  final Color bgStart;
  final Color bgEnd;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bgStart, bgEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accent.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final List<Color> colors;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.navy,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
