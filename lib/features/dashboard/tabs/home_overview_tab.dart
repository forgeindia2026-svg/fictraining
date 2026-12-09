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
    final isReady =
        controller.readinessStatus == ReadinessStatus.interviewReady;
    final nextStage = _nextActiveStage();

    final allModules = [
      ...controller.bankPrepModules.map(
        (m) => _LessonItem(
          module: m,
          badge: 'DAY ${m.dayNumber} • BANKING',
          accent: const Color(0xFF2563EB),
          icon: Icons.account_balance_rounded,
          stage: TrainingStage.bankPrep,
        ),
      ),
      if (controller.isStageUnlocked(TrainingStage.selfIntro))
        ...controller.selfIntroGuides.map(
          (m) => _LessonItem(
            module: m.copyWith(isCompleted: controller.isSelfIntroComplete),
            badge: 'SPEAKING STUDIO',
            accent: const Color(0xFF0D9488),
            icon: Icons.record_voice_over_rounded,
            stage: TrainingStage.selfIntro,
          ),
        ),
      if (controller.isStageUnlocked(TrainingStage.nism))
        ...controller.nismModules.map(
          (m) => _LessonItem(
            module: m,
            badge: 'NISM SERIES V-A',
            accent: const Color(0xFF7C3AED),
            icon: Icons.verified_user_rounded,
            stage: TrainingStage.nism,
          ),
        ),
    ];

    final completedLessons = allModules
        .where((x) => x.module.isCompleted)
        .length;
    final totalLessons = allModules.length;
    final qaCount = controller.interviewPrepQuestions.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        // 1. Clean Hero Welcome & Progress Card
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF2563EB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1D4ED8).withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 8),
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
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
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
                              radius: 22,
                              backgroundColor: const Color(0xFF0F172A),
                              child: Text(
                                candidate.fullName.isNotEmpty
                                    ? candidate.fullName[0].toUpperCase()
                                    : 'F',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 19,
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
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
                            ),
                            child: Text(
                              isReady ? 'INTERVIEW READY' : 'IN TRAINING',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.22),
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Overall Completion (${controller.completedStagesCount}/${TrainingStage.values.length} Stages • $completedLessons/$totalLessons Lessons)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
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
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: controller.overallProgressFraction,
                          minHeight: 8,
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

        // 2. Continue Learning Next Step Banner
        _SectionHeader(
          title: 'Continue Learning',
          actionLabel: 'View Map',
          onAction: () => onSwitchTab(1),
        ),
        const SizedBox(height: 8),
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
                color: const Color(0xFF7C3AED).withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _stageIcon(nextStage),
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'UP NEXT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE0E7FF),
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _stageTitle(nextStage),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _stageHint(nextStage, candidate.bank.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.88),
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
                    horizontal: 15,
                    vertical: 11,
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
        const SizedBox(height: 22),

        // 3. Your Courses & Lessons Carousel
        _SectionHeader(
          title: 'Your Courses & Lessons',
          actionLabel: 'All Notes',
          onAction: () => onSwitchTab(2),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 278,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: allModules.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final item = allModules[idx];
              return _LessonCarouselCard(
                item: item,
                index: idx + 1,
                onTap: () => _openStage(context, item.stage),
              );
            },
          ),
        ),
        const SizedBox(height: 22),

        // 4. Clean 2x2 Learning Hub Grid
        const Text(
          'Learning Hub',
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
              child: _HubTileCard(
                icon: Icons.question_answer_rounded,
                accent: const Color(0xFF2563EB),
                title: 'Interview Q&A',
                subtitle: '$qaCount Model Answers',
                onTap: () => onSwitchTab(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HubTileCard(
                icon: Icons.menu_book_rounded,
                accent: const Color(0xFF0D9488),
                title: 'Study Library',
                subtitle: 'Videos & PDFs',
                onTap: () => onSwitchTab(2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _HubTileCard(
                icon: Icons.video_call_rounded,
                accent: const Color(0xFF7C3AED),
                title: 'AI Interview',
                subtitle: controller.mockInterviewResult != null
                    ? 'Score: ${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                    : 'Live Voice & Cam',
                onTap: () => onSwitchTab(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HubTileCard(
                icon: Icons.workspace_premium_rounded,
                accent: const Color(0xFFD97706),
                title: 'Certificate',
                subtitle: isReady ? 'Ready to Download' : 'FIC Readiness PDF',
                onTap: () => _openStage(context, TrainingStage.certificate),
              ),
            ),
          ],
        ),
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

  String _stageHint(TrainingStage s, String bankName) => switch (s) {
    TrainingStage.bankPrep => 'Finish Day 1 & Day 2 $bankName modules',
    TrainingStage.assessment => 'Score ≥ 70% to unlock next stage',
    TrainingStage.selfIntro => 'Prepare your 60s banking pitch',
    TrainingStage.mockInterview => 'Speak live with Priya AI HR Panel',
    TrainingStage.grooming => 'Upload formal dress-code clip',
    TrainingStage.nism => 'Upload NISM scorecard for Admin check',
    TrainingStage.certificate => 'Download verified Interview Ready PDF',
  };

  void _openStage(BuildContext context, TrainingStage stage) {
    final Widget screen = switch (stage) {
      TrainingStage.bankPrep => BankPrepScreen(controller: controller),
      TrainingStage.assessment => AssessmentScreen(controller: controller),
      TrainingStage.selfIntro => SelfIntroScreen(controller: controller),
      TrainingStage.mockInterview => MockInterviewScreen(
        controller: controller,
      ),
      TrainingStage.grooming => GroomingScreen(controller: controller),
      TrainingStage.nism => NismScreen(controller: controller),
      TrainingStage.certificate => CertificateScreen(controller: controller),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _LessonItem {
  const _LessonItem({
    required this.module,
    required this.badge,
    required this.accent,
    required this.icon,
    required this.stage,
  });

  final StudyModule module;
  final String badge;
  final Color accent;
  final IconData icon;
  final TrainingStage stage;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: AppColors.accentBlue,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 17),
            ],
          ),
        ),
      ],
    );
  }
}

class _LessonCarouselCard extends StatelessWidget {
  const _LessonCarouselCard({
    required this.item,
    required this.index,
    required this.onTap,
  });

  final _LessonItem item;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = item.module;
    final gradientColors = switch (index % 3) {
      1 => const [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
      2 => const [Color(0xFF064E3B), Color(0xFF0D9488), Color(0xFF10B981)],
      _ => const [Color(0xFF312E81), Color(0xFF6D28D9), Color(0xFFA855F7)],
    };

    return SizedBox(
      width: 242,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: m.isCompleted
                    ? AppColors.success.withValues(alpha: 0.4)
                    : AppColors.border,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Udemy-style Visual Cover Banner
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 98,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -18,
                          top: -18,
                          child: Container(
                            width: 82,
                            height: 82,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              item.icon,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.badge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        if (m.isCompleted)
                          const Positioned(
                            bottom: 8,
                            right: 8,
                            child: CircleAvatar(
                              radius: 13,
                              backgroundColor: AppColors.success,
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  m.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    height: 1.22,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Forge India Connect • ${m.durationLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    _MiniTag(
                      icon: Icons.play_circle_filled_rounded,
                      label: 'Video',
                      color: item.accent,
                    ),
                    const _MiniTag(
                      icon: Icons.picture_as_pdf_rounded,
                      label: 'PDF',
                      color: Color(0xFFDC2626),
                    ),
                    const _MiniTag(
                      icon: Icons.style_rounded,
                      label: 'Cards',
                      color: Color(0xFF7C3AED),
                    ),
                    const _MiniTag(
                      icon: Icons.quiz_outlined,
                      label: 'Quiz',
                      color: Color(0xFF059669),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        m.isCompleted ? 'Completed' : 'Included',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: m.isCompleted
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      m.isCompleted ? 'Review →' : 'Start Lesson →',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: item.accent,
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
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HubTileCard extends StatelessWidget {
  const _HubTileCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
