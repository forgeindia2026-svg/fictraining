import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../certificate/certificate_screen.dart';

class ProfileVaultTab extends StatelessWidget {
  const ProfileVaultTab({super.key, required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final cert = controller.certificate;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Digital Candidate ID Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.navy, AppColors.royalBlue],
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
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          candidate.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          candidate.loginId,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _IdRow(icon: Icons.account_balance, text: candidate.bank.name),
              _IdRow(icon: Icons.email_outlined, text: candidate.email),
              _IdRow(icon: Icons.phone_outlined, text: candidate.phone),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Certificate Vault
        const Text(
          'Certificate Vault',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: (isReady ? AppColors.success : AppColors.warning)
                  .withValues(alpha: 0.12),
              child: Icon(
                Icons.workspace_premium_rounded,
                color: isReady ? AppColors.success : AppColors.warning,
              ),
            ),
            title: Text(
              isReady
                  ? 'FIC Completion Certificate Ready'
                  : 'Certificate Locked (In Progress)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              cert != null
                  ? 'ID: ${cert.certificateCode} • Overall ${cert.overallScore.toStringAsFixed(1)}%'
                  : 'Complete all 6 training stages & Admin verifications to unlock.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CertificateScreen(controller: controller),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Recent Activity / Notifications
        const Text(
          'Activity & Status Updates',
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
              _ActivityTile(
                icon: Icons.cloud_done_rounded,
                color: controller.isLiveMode
                    ? AppColors.success
                    : AppColors.accentBlue,
                title: controller.isLiveMode
                    ? 'Connected to Live Spring Boot API'
                    : 'Offline Demo Session Active',
                subtitle: controller.isLiveMode
                    ? controller.apiClient.baseUrl
                    : 'Sign in with Live API to sync with PostgreSQL & Ollama AI',
              ),
              const Divider(height: 1),
              _ActivityTile(
                icon: Icons.check_circle_outline_rounded,
                color: AppColors.royalBlue,
                title:
                    '${controller.completedStagesCount} of ${TrainingStage.values.length} Training Stages Completed',
                subtitle: isReady
                    ? 'Promoted to INTERVIEW READY status!'
                    : 'Keep going to reach Interview Ready status.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
          onPressed: controller.logout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign Out of FIC Training'),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _IdRow extends StatelessWidget {
  const _IdRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 16),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}
