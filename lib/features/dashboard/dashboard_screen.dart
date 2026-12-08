import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';
import '../assessment/assessment_screen.dart';
import '../bank_prep/bank_prep_screen.dart';
import '../certificate/certificate_screen.dart';
import '../grooming/grooming_screen.dart';
import '../mock_interview/mock_interview_screen.dart';
import '../nism/nism_screen.dart';
import '../self_intro/self_intro_screen.dart';
import 'tabs/home_overview_tab.dart';
import 'tabs/interviews_hub_tab.dart';
import 'tabs/library_hub_tab.dart';
import 'tabs/profile_vault_tab.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;

  static const _tabTitles = [
    'FIC Training',
    'Training Roadmap',
    'Study Library',
    'AI Interviews',
    'Candidate Profile',
  ];

  void _showNotificationsSheet() {
    final c = widget.controller;
    final items = <(IconData, Color, String, String)>[
      (
        Icons.account_balance_rounded,
        AppColors.navy,
        'Assigned to ${c.candidate?.bank.name ?? 'HDFC Bank'}',
        'Complete all 6 gated stages to reach Interview Ready status.',
      ),
      if (c.isAssessmentPassed)
        (
          Icons.emoji_events_rounded,
          AppColors.success,
          'Bank Assessment Passed (${c.bestAssessmentScore?.toStringAsFixed(0)}%)',
          'Self Introduction & AI Interview track unlocked.',
        ),
      if (c.mockInterviewResult != null)
        (
          Icons.psychology_rounded,
          c.mockInterviewResult!.passed ? AppColors.success : AppColors.warning,
          'AI Mock Interview Evaluated (${c.mockInterviewResult!.overallScore.toStringAsFixed(1)}%)',
          'Engine: ${c.mockInterviewResult!.engineLabel}',
        ),
      if (c.groomingSubmission.status == ReviewStatus.pending)
        (
          Icons.hourglass_top_rounded,
          AppColors.warning,
          'Grooming Video Pending Admin Review',
          'You will unlock NISM once Admin approves your clip.',
        ),
      if (c.readinessStatus == ReadinessStatus.interviewReady)
        (
          Icons.workspace_premium_rounded,
          AppColors.success,
          'Congratulations — INTERVIEW READY!',
          'Your FIC Training Completion Certificate is available in Profile.',
        ),
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        shrinkWrap: true,
        children: [
          const Text(
            'Training Notifications',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map(
            (n) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: n.$2.withValues(alpha: 0.12),
                  child: Icon(n.$1, color: n.$2, size: 20),
                ),
                title: Text(
                  n.$3,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(n.$4, style: const TextStyle(fontSize: 12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final bankCode = controller.candidate?.bank.code ?? 'HDFC';

    final pages = [
      HomeOverviewTab(
        controller: controller,
        onSwitchTab: (idx) => setState(() => _selectedIndex = idx),
      ),
      _RoadmapTab(controller: controller),
      LibraryHubTab(controller: controller),
      InterviewsHubTab(controller: controller),
      ProfileVaultTab(controller: controller),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.navy,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                _tabTitles[_selectedIndex],
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.navy,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.accentBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                bankCode,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentBlue,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _showNotificationsSheet,
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppColors.navy,
            ),
          ),
          if (controller.isLiveMode)
            IconButton(
              tooltip: 'Sync with Backend',
              onPressed: controller.isSyncing
                  ? null
                  : () => controller.refreshFromBackend(),
              icon: controller.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accentBlue,
                      ),
                    )
                  : const Icon(Icons.sync_rounded, color: AppColors.navy),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          indicatorColor: AppColors.accentBlue.withValues(alpha: 0.12),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.accentBlue),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon:
                  Icon(Icons.route_rounded, color: AppColors.accentBlue),
              label: 'Roadmap',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon:
                  Icon(Icons.menu_book_rounded, color: AppColors.accentBlue),
              label: 'Library',
            ),
            NavigationDestination(
              icon: Icon(Icons.video_call_outlined),
              selectedIcon:
                  Icon(Icons.video_call_rounded, color: AppColors.accentBlue),
              label: 'Interview',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon:
                  Icon(Icons.person_rounded, color: AppColors.accentBlue),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadmapStageMeta {
  const _RoadmapStageMeta({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.metaTag,
    required this.icon,
    required this.isUnlocked,
    required this.isCompleted,
    required this.statusLabel,
    required this.onTap,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final String metaTag;
  final IconData icon;
  final bool isUnlocked;
  final bool isCompleted;
  final String statusLabel;
  final VoidCallback onTap;
}

class _RoadmapTab extends StatelessWidget {
  const _RoadmapTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;

    final stages = <_RoadmapStageMeta>[
      _RoadmapStageMeta(
        stepNumber: 1,
        title: 'Day 1–2 Bank Preparation',
        subtitle:
            'Video lessons, PDF study notes & quick checks for ${candidate.bank.name}',
        metaTag:
            '${controller.bankPrepModules.length} Lessons • Study Notes',
        icon: Icons.play_lesson_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.bankPrep),
        isCompleted: controller.isStageCompleted(TrainingStage.bankPrep),
        statusLabel: controller.isBankPrepComplete
            ? 'Completed'
            : '${controller.bankPrepModules.where((m) => m.isCompleted).length}/${controller.bankPrepModules.length} Done',
        onTap: () => _open(context, BankPrepScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 2,
        title: 'Bank Assessment Test',
        subtitle: 'Interactive banking & KYC quiz with instant scorecard',
        metaTag: '70% Pass Mark • Unlimited Retries',
        icon: Icons.quiz_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.assessment),
        isCompleted: controller.isStageCompleted(TrainingStage.assessment),
        statusLabel: controller.isAssessmentPassed
            ? 'Passed ${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
            : controller.assessmentAttempts.isNotEmpty
                ? 'Retry Needed'
                : 'Up Next',
        onTap: () => _open(context, AssessmentScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 3,
        title: 'Self Introduction Workshop',
        subtitle: 'Guided trainer demo video & personal banking pitch builder',
        metaTag: 'Trainer Guide • Script Builder',
        icon: Icons.record_voice_over_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.selfIntro),
        isCompleted: controller.isStageCompleted(TrainingStage.selfIntro),
        statusLabel: controller.isSelfIntroComplete ? 'Completed' : 'Pending',
        onTap: () => _open(context, SelfIntroScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 4,
        title: 'AI Video Mock Interview',
        subtitle: 'Live HR panel interview with camera recording & AI feedback',
        metaTag: 'Live Video • Voice AI',
        icon: Icons.video_call_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.mockInterview),
        isCompleted: controller.isStageCompleted(TrainingStage.mockInterview),
        statusLabel: controller.mockInterviewResult == null
            ? 'Not Attempted'
            : controller.isMockInterviewPassed
                ? 'Passed ${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                : 'Retry Needed',
        onTap: () =>
            _open(context, MockInterviewScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 5,
        title: 'Grooming & Etiquette Video',
        subtitle: 'Upload a short formal banking attire introduction clip',
        metaTag: 'Dress Code • Mentor Review',
        icon: Icons.checkroom_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.grooming),
        isCompleted: controller.isStageCompleted(TrainingStage.grooming),
        statusLabel: _reviewLabel(
          controller.groomingSubmission.status,
          score: controller.groomingSubmission.score,
        ),
        onTap: () => _open(context, GroomingScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 6,
        title: 'NISM Study & Verification',
        subtitle: 'Complete NISM V-A chapters & verify your exam result',
        metaTag: 'Chapters • Certificate Check',
        icon: Icons.verified_user_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.nism),
        isCompleted: controller.isStageCompleted(TrainingStage.nism),
        statusLabel: _reviewLabel(
          controller.nismSubmission.status,
          score: controller.nismSubmission.verifiedScore,
        ),
        onTap: () => _open(context, NismScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 7,
        title: 'Interview Ready & Certificate',
        subtitle: 'Download your QR-verified FIC Banking Completion Certificate',
        metaTag: 'Verified PDF Credential',
        icon: Icons.workspace_premium_rounded,
        isUnlocked: controller.isStageUnlocked(TrainingStage.certificate),
        isCompleted: controller.isStageCompleted(TrainingStage.certificate),
        statusLabel: isReady ? 'Certified' : 'Final Milestone',
        onTap: () => _open(context, CertificateScreen(controller: controller)),
      ),
    ];

    final completedCount = stages.where((s) => s.isCompleted).length;
    final progressRatio = completedCount / stages.length;
    final currentActive = stages.firstWhere(
      (s) => s.isUnlocked && !s.isCompleted,
      orElse: () => stages.last,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Modern Study Progress Header Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF2563EB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.accentBlue.withValues(alpha: 0.24),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${candidate.bank.name.toUpperCase()} LEARNING PATH',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(progressRatio * 100).round()}%',
                    style: const TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                isReady
                    ? 'All 7 Stages Completed!'
                    : '$completedCount of ${stages.length} Modules Mastered',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isReady
                    ? 'You are verified Interview Ready for ${candidate.bank.name}.'
                    : 'Current focus: Step ${currentActive.stepNumber} — ${currentActive.title}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progressRatio,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF34D399),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: currentActive.onTap,
                  icon: Icon(
                    isReady
                        ? Icons.workspace_premium_rounded
                        : Icons.play_arrow_rounded,
                    size: 20,
                  ),
                  label: Text(
                    isReady
                        ? 'View Verified Certificate'
                        : 'Continue Step ${currentActive.stepNumber}: ${currentActive.title}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Row(
          children: [
            const Text(
              '7-Stage Course Timeline',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const Spacer(),
            Text(
              'Tap active step to learn',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        ...List.generate(stages.length, (i) {
          final meta = stages[i];
          final isCurrent = meta.isUnlocked && !meta.isCompleted;
          return _TimelineStageItem(
            meta: meta,
            isCurrent: isCurrent,
            isLast: i == stages.length - 1,
          );
        }),
      ],
    );
  }

  String _reviewLabel(ReviewStatus status, {double? score}) {
    switch (status) {
      case ReviewStatus.notSubmitted:
        return 'Not Uploaded';
      case ReviewStatus.pending:
        return 'In Review';
      case ReviewStatus.approved:
        return score != null
            ? 'Verified ${score.toStringAsFixed(0)}%'
            : 'Approved';
      case ReviewStatus.rejected:
        return 'Re-upload Needed';
    }
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }
}

class _TimelineStageItem extends StatelessWidget {
  const _TimelineStageItem({
    required this.meta,
    required this.isCurrent,
    required this.isLast,
  });

  final _RoadmapStageMeta meta;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final Color accent = meta.isCompleted
        ? AppColors.success
        : isCurrent
            ? AppColors.accentBlue
            : const Color(0xFF94A3B8);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left Connected Timeline Rail
          SizedBox(
            width: 34,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: meta.isCompleted
                        ? AppColors.success
                        : isCurrent
                            ? AppColors.accentBlue
                            : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent,
                      width: isCurrent ? 3 : 2,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: AppColors.accentBlue.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: meta.isCompleted
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 16,
                          )
                        : !meta.isUnlocked
                            ? const Icon(
                                Icons.lock_rounded,
                                color: Color(0xFF94A3B8),
                                size: 13,
                              )
                            : Text(
                                '${meta.stepNumber}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent ? Colors.white : accent,
                                ),
                              ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: meta.isCompleted
                            ? AppColors.success.withValues(alpha: 0.45)
                            : AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Right Course Module Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Opacity(
                opacity: meta.isUnlocked ? 1.0 : 0.62,
                child: Material(
                  color: isCurrent ? const Color(0xFFF8FBFF) : Colors.white,
                  elevation: isCurrent ? 3 : 1,
                  shadowColor: isCurrent
                      ? AppColors.accentBlue.withValues(alpha: 0.18)
                      : const Color(0x141E1B4B),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: isCurrent
                          ? AppColors.accentBlue
                          : meta.isCompleted
                              ? AppColors.success.withValues(alpha: 0.35)
                              : AppColors.border,
                      width: isCurrent ? 1.8 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: meta.isUnlocked
                        ? meta.onTap
                        : () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Complete the previous stage to unlock this step.',
                                ),
                              ),
                            );
                          },
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isCurrent
                                      ? 'IN PROGRESS • STEP ${meta.stepNumber}'
                                      : 'STEP ${meta.stepNumber}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  meta.statusLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(meta.icon, color: accent, size: 21),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      meta.title,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      meta.subtitle,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  meta.metaTag,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary
                                        .withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                              if (isCurrent)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentBlue,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Continue',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 2),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        color: Colors.white,
                                        size: 13,
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Icon(
                                  meta.isUnlocked
                                      ? Icons.chevron_right_rounded
                                      : Icons.lock_outline_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
