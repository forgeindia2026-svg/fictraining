import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../bank_prep/bank_prep_screen.dart';
import '../../grooming/grooming_screen.dart';
import '../../nism/nism_screen.dart';
import '../../self_intro/self_intro_screen.dart';

class LibraryHubTab extends StatefulWidget {
  const LibraryHubTab({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<LibraryHubTab> createState() => _LibraryHubTabState();
}

class _LibraryHubTabState extends State<LibraryHubTab> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final bankName = widget.controller.candidate?.bank.name ?? 'HDFC Bank';
    final prepDone =
        widget.controller.bankPrepModules.where((m) => m.isCompleted).length;
    final prepTotal = widget.controller.bankPrepModules.length;
    final nismDone =
        widget.controller.nismModules.where((m) => m.isCompleted).length;
    final nismTotal = widget.controller.nismModules.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Banking Study Library',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Self-paced video lectures, downloadable PDFs, and NISM guides for $bankName.',
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Bank Prep', 'NISM V-A', 'Interview Guides']
                .map(
                  (chip) {
                    final selected = _selectedFilter == chip;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          chip,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: selected
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                        selectedColor: AppColors.accentBlue,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected
                              ? AppColors.accentBlue
                              : AppColors.border,
                        ),
                        showCheckmark: false,
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = chip),
                      ),
                    );
                  },
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 16),
        if (_selectedFilter == 'All' || _selectedFilter == 'Bank Prep')
          _CourseCard(
            badge: 'DAY 1 & DAY 2',
            title: '$bankName Retail Banking Track',
            subtitle: 'CASA, KYC/AML, Retail Loans & Branch Operations',
            progressLabel: '$prepDone / $prepTotal Modules Done',
            progress: prepTotal == 0 ? 0 : prepDone / prepTotal,
            icon: Icons.account_balance_rounded,
            color: AppColors.navy,
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BankPrepScreen(controller: widget.controller),
              ),
            ),
          ),
        if (_selectedFilter == 'All' || _selectedFilter == 'NISM V-A')
          _CourseCard(
            badge: 'CERTIFICATION',
            title: 'NISM Series V-A: Mutual Fund Distributors',
            subtitle: 'SEBI framework, NAV, SIP/SWP & exam prep notes',
            progressLabel: '$nismDone / $nismTotal Chapters Done',
            progress: nismTotal == 0 ? 0 : nismDone / nismTotal,
            icon: Icons.verified_user_rounded,
            color: AppColors.success,
            locked: !widget.controller.isStageUnlocked(TrainingStage.nism),
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NismScreen(controller: widget.controller),
              ),
            ),
          ),
        if (_selectedFilter == 'All' || _selectedFilter == 'Interview Guides') ...[
          _CourseCard(
            badge: 'COMMUNICATION',
            title: 'Self-Introduction Script Builder',
            subtitle: '4-part banking pitch framework & rehearsal guide',
            progressLabel: widget.controller.isSelfIntroComplete
                ? 'Script Ready'
                : 'Not Completed',
            progress: widget.controller.isSelfIntroComplete ? 1.0 : 0.0,
            icon: Icons.record_voice_over_rounded,
            color: AppColors.accentBlue,
            locked: !widget.controller.isStageUnlocked(TrainingStage.selfIntro),
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SelfIntroScreen(controller: widget.controller),
              ),
            ),
          ),
          _CourseCard(
            badge: 'ETIQUETTE',
            title: 'Banking Grooming & Dress Code Guide',
            subtitle: 'Formal attire checklist, posture & video submission',
            progressLabel: widget.controller.isGroomingApproved
                ? 'Approved'
                : 'Checklist & Video',
            progress: widget.controller.isGroomingApproved ? 1.0 : 0.25,
            icon: Icons.checkroom_rounded,
            color: AppColors.warning,
            locked: !widget.controller.isStageUnlocked(TrainingStage.grooming),
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GroomingScreen(controller: widget.controller),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          color: AppColors.navy.withValues(alpha: 0.04),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Banking Terms Glossary',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppColors.navy,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '• CASA: Current Account & Savings Account low-cost deposit ratio.\n'
                  '• KYC / OVD: Know Your Customer using Aadhaar, PAN, Passport, or DL.\n'
                  '• FOIR: Fixed Obligation to Income Ratio used in loan underwriting.\n'
                  '• NAV: Net Asset Value per unit of a Mutual Fund scheme.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.progressLabel,
    required this.progress,
    required this.icon,
    required this.color,
    required this.onOpen,
    this.locked = false,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String progressLabel;
  final double progress;
  final IconData icon;
  final Color color;
  final VoidCallback onOpen;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: locked ? 0.65 : 1.0,
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: locked
                ? () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Complete prior roadmap stages to unlock this course.',
                        ),
                      ),
                    );
                  }
                : onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          locked ? Icons.lock_outline_rounded : icon,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              badge,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: color,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        progressLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${(progress * 100).round()}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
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
