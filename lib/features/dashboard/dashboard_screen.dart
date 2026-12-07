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
        titleSpacing: 16,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF1D4ED8)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                _tabTitles[_selectedIndex],
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                ),
              ),
            ),
            if (controller.isLiveMode) ...[
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF34D399),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _showNotificationsSheet,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          if (controller.isLiveMode)
            IconButton(
              tooltip: 'Sync with Spring Boot',
              onPressed: controller.isSyncing
                  ? null
                  : () => controller.refreshFromBackend(),
              icon: controller.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.accentBlue.withValues(alpha: 0.14),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.navy),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded, color: AppColors.navy),
            label: 'Roadmap',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded, color: AppColors.navy),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.video_call_outlined),
            selectedIcon: Icon(Icons.video_call_rounded, color: AppColors.navy),
            label: 'Interview',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.navy),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _RoadmapTab extends StatelessWidget {
  const _RoadmapTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '7-Stage Recruitment Pipeline',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Each stage unlocks automatically after passing the previous requirement for ${candidate.bank.name}.',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _StageCard(
          stepNumber: 1,
          title: 'Day 1–2 Bank Preparation',
          subtitle:
              '${candidate.bank.name} retail banking, KYC, loans & branch operations',
          icon: Icons.menu_book_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.bankPrep),
          isCompleted: controller.isStageCompleted(TrainingStage.bankPrep),
          statusLabel: controller.isBankPrepComplete
              ? 'Completed'
              : '${controller.bankPrepModules.where((m) => m.isCompleted).length}/${controller.bankPrepModules.length} Modules',
          onTap: () => _open(context, BankPrepScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 2,
          title: 'Bank Assessment Test',
          subtitle: 'Pass ≥ 70% to unlock next stage • Retry enabled if failed',
          icon: Icons.quiz_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.assessment),
          isCompleted: controller.isStageCompleted(TrainingStage.assessment),
          statusLabel: controller.isAssessmentPassed
              ? 'Passed (${controller.bestAssessmentScore!.toStringAsFixed(0)}%)'
              : controller.assessmentAttempts.isNotEmpty
                  ? 'Retry Needed'
                  : 'Not Started',
          onTap: () => _open(context, AssessmentScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 3,
          title: 'Self Introduction Preparation',
          subtitle: 'Craft and rehearse your professional banking introduction',
          icon: Icons.record_voice_over_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.selfIntro),
          isCompleted: controller.isStageCompleted(TrainingStage.selfIntro),
          statusLabel:
              controller.isSelfIntroComplete ? 'Completed' : 'Pending',
          onTap: () => _open(context, SelfIntroScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 4,
          title: 'AI Video Mock Interview',
          subtitle: 'Live Camera + Neural Voice + Strict Ollama HR Analysis',
          icon: Icons.video_call_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.mockInterview),
          isCompleted:
              controller.isStageCompleted(TrainingStage.mockInterview),
          statusLabel: controller.mockInterviewResult == null
              ? 'Not Attempted'
              : controller.isMockInterviewPassed
                  ? 'Passed (${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%)'
                  : 'Retry Needed',
          onTap: () =>
              _open(context, MockInterviewScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 5,
          title: 'Grooming & Dress Code Video',
          subtitle: 'Follow formal dress code & upload verification video (S3)',
          icon: Icons.videocam_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.grooming),
          isCompleted: controller.isStageCompleted(TrainingStage.grooming),
          statusLabel: _reviewLabel(
            controller.groomingSubmission.status,
            score: controller.groomingSubmission.score,
          ),
          onTap: () => _open(context, GroomingScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 6,
          title: 'NISM Study & Exam Verification',
          subtitle: 'Study NISM materials & upload exam result screenshot',
          icon: Icons.verified_user_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.nism),
          isCompleted: controller.isStageCompleted(TrainingStage.nism),
          statusLabel: _reviewLabel(
            controller.nismSubmission.status,
            score: controller.nismSubmission.verifiedScore,
          ),
          onTap: () => _open(context, NismScreen(controller: controller)),
        ),
        _StageCard(
          stepNumber: 7,
          title: 'Interview Ready & FIC Certificate',
          subtitle:
              'Overall score summary & verified FIC Completion Certificate',
          icon: Icons.workspace_premium_rounded,
          isUnlocked: controller.isStageUnlocked(TrainingStage.certificate),
          isCompleted: controller.isStageCompleted(TrainingStage.certificate),
          statusLabel: isReady ? 'Interview Ready' : 'Complete All Stages',
          onTap: () =>
              _open(context, CertificateScreen(controller: controller)),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  String _reviewLabel(ReviewStatus status, {double? score}) {
    switch (status) {
      case ReviewStatus.notSubmitted:
        return 'Not Uploaded';
      case ReviewStatus.pending:
        return 'Admin Review Pending';
      case ReviewStatus.approved:
        return score != null
            ? 'Verified (${score.toStringAsFixed(0)}%)'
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

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isUnlocked,
    required this.isCompleted,
    required this.statusLabel,
    required this.onTap,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isUnlocked;
  final bool isCompleted;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = isCompleted
        ? AppColors.success
        : isUnlocked
            ? AppColors.accentBlue
            : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: isUnlocked ? 1.0 : 0.62,
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: isUnlocked
                ? onTap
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
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isCompleted
                          ? Icons.check_circle_rounded
                          : isUnlocked
                              ? icon
                              : Icons.lock_outline_rounded,
                      color: badgeColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'STAGE $stepNumber',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: badgeColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isUnlocked
                        ? Icons.chevron_right_rounded
                        : Icons.lock_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
