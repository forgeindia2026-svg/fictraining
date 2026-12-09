import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B193D),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 2,
        shadowColor: const Color(0xFF0B193D).withValues(alpha: 0.25),
        titleSpacing: 14,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF0B193D), Color(0xFF15357A), Color(0xFF1D4ED8)],
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Container(
            height: 1.5,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFFACC15).withValues(alpha: 0.7),
                  Colors.white.withValues(alpha: 0.18),
                ],
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(10),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8.5),
                child: Image.asset(
                  'assets/images/fic_logo.png',
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                _tabTitles[_selectedIndex],
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: Colors.white,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                ),
              ),
              child: Text(
                bankCode,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Notifications',
            onPressed: _showNotificationsSheet,
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
            ),
          ),
          if (controller.isLiveMode)
            IconButton(
              visualDensity: VisualDensity.compact,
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
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync_rounded, color: Colors.white),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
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
              selectedIcon: Icon(
                Icons.home_rounded,
                color: AppColors.accentBlue,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(
                Icons.route_rounded,
                color: AppColors.accentBlue,
              ),
              label: 'Roadmap',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(
                Icons.menu_book_rounded,
                color: AppColors.accentBlue,
              ),
              label: 'Library',
            ),
            NavigationDestination(
              icon: Icon(Icons.video_call_outlined),
              selectedIcon: Icon(
                Icons.video_call_rounded,
                color: AppColors.accentBlue,
              ),
              label: 'Interview',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(
                Icons.person_rounded,
                color: AppColors.accentBlue,
              ),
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
    required this.actionText,
    required this.pillText,
    required this.visualLabel,
    required this.icon,
    required this.gradient,
    required this.isUnlocked,
    required this.isCompleted,
    required this.onTap,
  });

  final int stepNumber;
  final String title;
  final String actionText;
  final String pillText;
  final String visualLabel;
  final IconData icon;
  final List<Color> gradient;
  final bool isUnlocked;
  final bool isCompleted;
  final VoidCallback onTap;
}

class _RoadmapTab extends StatelessWidget {
  const _RoadmapTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final isReady =
        controller.readinessStatus == ReadinessStatus.interviewReady;
    final prepTotal = controller.bankPrepModules.length;
    final prepDone = controller.bankPrepModules
        .where((m) => m.isCompleted)
        .length;

    final stages = <_RoadmapStageMeta>[
      _RoadmapStageMeta(
        stepNumber: 1,
        title: controller.bankPrepStageLabel,
        pillText: controller.isBankPrepComplete
            ? 'COMPLETED'
            : 'ACTIVE • STEP 1',
        actionText: controller.isBankPrepComplete
            ? '$prepTotal lessons • Review →'
            : '$prepDone/$prepTotal lessons • Explore →',
        visualLabel: 'LESSONS',
        icon: Icons.play_lesson_rounded,
        gradient: const [Color(0xFF1D4ED8), Color(0xFF38BDF8)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.bankPrep),
        isCompleted: controller.isStageCompleted(TrainingStage.bankPrep),
        onTap: () => _open(context, BankPrepScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 2,
        title: 'Bank Assessment Test',
        pillText: controller.isAssessmentPassed
            ? 'PASSED ${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
            : controller.isStageUnlocked(TrainingStage.assessment)
            ? 'START QUIZ'
            : 'STEP 2 • LOCKED',
        actionText: controller.isAssessmentPassed
            ? 'Score ${controller.bestAssessmentScore!.toStringAsFixed(0)}% • Review →'
            : 'Banking & KYC quiz • Explore →',
        visualLabel: 'MCQ QUIZ',
        icon: Icons.quiz_rounded,
        gradient: const [Color(0xFF059669), Color(0xFF34D399)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.assessment),
        isCompleted: controller.isStageCompleted(TrainingStage.assessment),
        onTap: () => _open(context, AssessmentScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 3,
        title: 'Self Introduction Workshop',
        pillText: controller.isSelfIntroComplete
            ? 'COMPLETED'
            : controller.isStageUnlocked(TrainingStage.selfIntro)
            ? 'UP NEXT'
            : 'STEP 3 • LOCKED',
        actionText: controller.isSelfIntroComplete
            ? 'Pitch saved • Review →'
            : 'Trainer video & script • Explore →',
        visualLabel: 'PITCH',
        icon: Icons.record_voice_over_rounded,
        gradient: const [Color(0xFFD97706), Color(0xFFFBBF24)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.selfIntro),
        isCompleted: controller.isStageCompleted(TrainingStage.selfIntro),
        onTap: () => _open(context, SelfIntroScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 4,
        title: 'AI Video Mock Interview',
        pillText: controller.isMockInterviewPassed
            ? 'PASSED ${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
            : controller.isStageUnlocked(TrainingStage.mockInterview)
            ? (controller.mockInterviewResult != null
                  ? 'RETRY READY'
                  : 'LIVE INTERVIEW')
            : 'STEP 4 • LOCKED',
        actionText: controller.isMockInterviewPassed
            ? 'View scorecard • Explore →'
            : 'Live camera & AI HR • Start →',
        visualLabel: 'AI CAM',
        icon: Icons.video_call_rounded,
        gradient: const [Color(0xFF6D28D9), Color(0xFFA855F7)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.mockInterview),
        isCompleted: controller.isStageCompleted(TrainingStage.mockInterview),
        onTap: () =>
            _open(context, MockInterviewScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 5,
        title: 'Grooming & Dress Code',
        pillText: controller.isStageCompleted(TrainingStage.grooming)
            ? 'APPROVED'
            : controller.isStageUnlocked(TrainingStage.grooming)
            ? 'SUBMIT CLIP'
            : 'STEP 5 • LOCKED',
        actionText: _reviewAction(
          controller.groomingSubmission.status,
          defaultText: 'Formal attire video • Explore →',
          score: controller.groomingSubmission.score,
        ),
        visualLabel: 'ATTIRE',
        icon: Icons.checkroom_rounded,
        gradient: const [Color(0xFFE11D48), Color(0xFFFB7185)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.grooming),
        isCompleted: controller.isStageCompleted(TrainingStage.grooming),
        onTap: () => _open(context, GroomingScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 6,
        title: 'NISM Study & Verification',
        pillText: controller.isStageCompleted(TrainingStage.nism)
            ? 'VERIFIED'
            : controller.isStageUnlocked(TrainingStage.nism)
            ? 'EXAM CHECK'
            : 'STEP 6 • LOCKED',
        actionText: _reviewAction(
          controller.nismSubmission.status,
          defaultText: 'NISM V-A chapters • Explore →',
          score: controller.nismSubmission.verifiedScore,
        ),
        visualLabel: 'NISM V-A',
        icon: Icons.verified_user_rounded,
        gradient: const [Color(0xFF0D9488), Color(0xFF2DD4BF)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.nism),
        isCompleted: controller.isStageCompleted(TrainingStage.nism),
        onTap: () => _open(context, NismScreen(controller: controller)),
      ),
      _RoadmapStageMeta(
        stepNumber: 7,
        title: 'FIC Completion Certificate',
        pillText: isReady ? 'INTERVIEW READY' : 'FINAL MILESTONE',
        actionText: isReady
            ? 'QR PDF Certificate • Download →'
            : 'Complete stages 1–6 • View →',
        visualLabel: 'CERTIFIED',
        icon: Icons.workspace_premium_rounded,
        gradient: const [Color(0xFF1E1B4B), Color(0xFF2563EB)],
        isUnlocked: controller.isStageUnlocked(TrainingStage.certificate),
        isCompleted: controller.isStageCompleted(TrainingStage.certificate),
        onTap: () => _open(context, CertificateScreen(controller: controller)),
      ),
    ];

    final visibleStages = stages.where((s) => s.isUnlocked).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Text(
          '${candidate.bank.name} Learning Modules',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 14),
        ...visibleStages.map(
          (stage) => _CleanStageCard(
            meta: stage,
            isActive: stage.isUnlocked && !stage.isCompleted,
          ),
        ),
      ],
    );
  }

  String _reviewAction(
    ReviewStatus status, {
    required String defaultText,
    double? score,
  }) {
    switch (status) {
      case ReviewStatus.notSubmitted:
        return defaultText;
      case ReviewStatus.pending:
        return 'Admin review pending • View →';
      case ReviewStatus.approved:
        return score != null
            ? 'Verified ${score.toStringAsFixed(0)}% • View →'
            : 'Approved • View →';
      case ReviewStatus.rejected:
        return 'Re-upload clip • Open →';
    }
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _CleanStageCard extends StatelessWidget {
  const _CleanStageCard({required this.meta, required this.isActive});

  final _RoadmapStageMeta meta;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final Color pillBg;
    final Color pillFg;
    if (meta.isCompleted) {
      pillBg = const Color(0xFFECFDF5);
      pillFg = const Color(0xFF059669);
    } else if (isActive) {
      pillBg = const Color(0xFFFFF4ED);
      pillFg = const Color(0xFFEA580C);
    } else {
      pillBg = const Color(0xFFF1F5F9);
      pillFg = const Color(0xFF64748B);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Opacity(
        opacity: meta.isUnlocked ? 1.0 : 0.72,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isActive
                  ? const Color(0xFFBFDBFE)
                  : const Color(0xFFE2E8F0),
              width: isActive ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: meta.isUnlocked
                  ? meta.onTap
                  : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Complete the previous stage to unlock this module.',
                          ),
                        ),
                      );
                    },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    // Left Rounded Visual Module Tile (Matching Clean Card Layout)
                    _StageVisualTile(meta: meta),
                    const SizedBox(width: 16),

                    // Right Clean 3-Line Stack (Pill -> Title -> Blue Link)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: pillBg,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              meta.pillText,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: pillFg,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            meta.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            meta.isUnlocked
                                ? meta.actionText
                                : 'Complete Stage ${meta.stepNumber - 1} to unlock',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: meta.isUnlocked
                                  ? const Color(0xFF1D4ED8)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageVisualTile extends StatelessWidget {
  const _StageVisualTile({required this.meta});

  final _RoadmapStageMeta meta;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 86,
      height: 86,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: meta.isUnlocked
              ? meta.gradient
              : [const Color(0xFF94A3B8), const Color(0xFFCBD5E1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Positioned(
              top: -18,
              right: -18,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
            ),
            Positioned(
              bottom: -22,
              left: -14,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      meta.isUnlocked ? meta.icon : Icons.lock_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    meta.visualLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
