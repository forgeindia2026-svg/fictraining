import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../certificate/certificate_screen.dart';
import '../../grooming/grooming_screen.dart';
import '../../nism/nism_screen.dart';

class ProfileVaultTab extends StatelessWidget {
  const ProfileVaultTab({super.key, required this.controller});

  final TrainingController controller;

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'FC';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  (String, Color, Color) _reviewBadge(ReviewStatus status, double? score) {
    switch (status) {
      case ReviewStatus.approved:
        return (
          score != null ? 'Approved • ${score.toStringAsFixed(0)}%' : 'Approved',
          const Color(0xFF059669),
          const Color(0xFFECFDF5),
        );
      case ReviewStatus.pending:
        return (
          'In Review',
          const Color(0xFFD97706),
          const Color(0xFFFFFBEB),
        );
      case ReviewStatus.rejected:
        return (
          'Retry Needed',
          const Color(0xFFDC2626),
          const Color(0xFFFEF2F2),
        );
      case ReviewStatus.notSubmitted:
        return (
          'Not Submitted',
          const Color(0xFF64748B),
          const Color(0xFFF1F5F9),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final cert = controller.certificate;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;
    final groomingBadge = _reviewBadge(
      controller.groomingSubmission.status,
      controller.groomingSubmission.score,
    );
    final nismBadge = _reviewBadge(
      controller.nismSubmission.status,
      controller.nismSubmission.verifiedScore,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // 1. Modern Candidate Identity & Performance Hero Card
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF0F172A),
                Color(0xFF1E3A8A),
                Color(0xFF2563EB),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1D4ED8).withValues(alpha: 0.24),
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
                  right: -30,
                  top: -36,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFFFACC15)],
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 28,
                              backgroundColor: const Color(0xFF0F172A),
                              child: Text(
                                _initials(candidate.fullName),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  candidate.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        candidate.loginId,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isReady
                                            ? const Color(0xFF10B981)
                                            : const Color(0xFFF59E0B),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        isReady
                                            ? 'INTERVIEW READY'
                                            : 'IN TRAINING',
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
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${candidate.bank.name} • ${candidate.bank.roleTitle}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // 3-Column Performance Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ProfileMetricCell(
                                label: 'Stages Done',
                                value:
                                    '${controller.completedStagesCount} / ${TrainingStage.values.length}',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            Expanded(
                              child: _ProfileMetricCell(
                                label: 'Quiz Best',
                                value: controller.bestAssessmentScore != null
                                    ? '${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
                                    : '—',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            Expanded(
                              child: _ProfileMetricCell(
                                label: 'AI Interview',
                                value: controller.mockInterviewResult != null
                                    ? '${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                                    : '—',
                              ),
                            ),
                          ],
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

        // 2. Candidate Details Card
        const Text(
          'Candidate Details',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _DetailInfoRow(
                icon: Icons.account_balance_rounded,
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF2563EB),
                label: 'Assigned Partner Bank',
                value: candidate.bank.name,
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              _DetailInfoRow(
                icon: Icons.mail_outline_rounded,
                iconBg: const Color(0xFFF0FDFA),
                iconColor: const Color(0xFF0D9488),
                label: 'Registered Email',
                value: candidate.email,
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              _DetailInfoRow(
                icon: Icons.phone_outlined,
                iconBg: const Color(0xFFF5F3FF),
                iconColor: const Color(0xFF7C3AED),
                label: 'Mobile Number',
                value: candidate.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 3. Certifications & Verifications
        const Text(
          'Certifications & Verifications',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isReady
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color: isReady
                        ? const Color(0xFF059669)
                        : const Color(0xFFD97706),
                    size: 22,
                  ),
                ),
                title: Text(
                  isReady
                      ? 'FIC Completion Certificate'
                      : 'FIC Readiness Certificate',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                subtitle: Text(
                  cert != null
                      ? 'Cert ID: ${cert.certificateCode} • Score ${cert.overallScore.toStringAsFixed(0)}%'
                      : 'Unlocks automatically after completing all training stages',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CertificateScreen(controller: controller),
                  ),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              _VerificationStatusRow(
                icon: Icons.videocam_outlined,
                title: 'Grooming & Attire Review',
                badgeText: groomingBadge.$1,
                badgeFg: groomingBadge.$2,
                badgeBg: groomingBadge.$3,
                onTap: controller.isStageUnlocked(TrainingStage.grooming)
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                GroomingScreen(controller: controller),
                          ),
                        )
                    : null,
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              _VerificationStatusRow(
                icon: Icons.verified_user_outlined,
                title: 'NISM Series V-A Scorecard',
                badgeText: nismBadge.$1,
                badgeFg: nismBadge.$2,
                badgeBg: nismBadge.$3,
                onTap: controller.isStageUnlocked(TrainingStage.nism)
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => NismScreen(controller: controller),
                          ),
                        )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 4. Clean Sign Out Action
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              backgroundColor: Colors.white,
              side: BorderSide(color: AppColors.danger.withValues(alpha: 0.35)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: controller.logout,
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: const Text(
              'Sign Out',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Forge India Connect • Banking Recruitment Training',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ProfileMetricCell extends StatelessWidget {
  const _ProfileMetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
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

class _VerificationStatusRow extends StatelessWidget {
  const _VerificationStatusRow({
    required this.icon,
    required this.title,
    required this.badgeText,
    required this.badgeFg,
    required this.badgeBg,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String badgeText;
  final Color badgeFg;
  final Color badgeBg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, color: AppColors.navy, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: badgeFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
