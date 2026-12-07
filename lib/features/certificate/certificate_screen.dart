import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../state/training_controller.dart';

class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final cert = controller.certificate;
    final overall = controller.overallScore;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Interview Ready & Certificate'),
      ),
      body: cert == null || overall == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Complete all 6 training stages and pass Admin verifications to unlock your FIC Training Completion Certificate.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'STATUS: INTERVIEW READY',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              'Overall Weighted Score: ${overall.toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Score Breakdown',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _ScoreRow(
                          label: 'Bank Assessment (25%)',
                          score: controller.bestAssessmentScore ?? 0,
                        ),
                        _ScoreRow(
                          label: 'AI Mock Interview (30%)',
                          score: controller.mockInterviewResult?.overallScore ??
                              0,
                        ),
                        _ScoreRow(
                          label: 'Grooming Evaluation (20%)',
                          score: controller.groomingSubmission.score ?? 0,
                        ),
                        _ScoreRow(
                          label: 'NISM Verified Result (25%)',
                          score: controller.nismSubmission.verifiedScore ?? 0,
                        ),
                        const Divider(height: 20),
                        _ScoreRow(
                          label: 'Final Overall Score',
                          score: overall,
                          isBold: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.gold, width: 2.2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navy.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: AppColors.gold,
                        size: 46,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'FIC TRAINING COMPLETION CERTIFICATE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'This is to certify that',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cert.candidateName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'has successfully completed the ${cert.bankName} Banking Recruitment Readiness Program including Assessment, AI Mock Interview, Grooming, and NISM Certification with an Overall Score of ${cert.overallScore.toStringAsFixed(1)}%.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 32,
                              color: AppColors.navy,
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cert ID: ${cert.certificateCode}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                Text(
                                  cert.verifyUrl,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () async {
                    await FicPdfHelper.downloadCertificatePdf(cert);
                  },
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Download Verified PDF Certificate'),
                ),
              ],
            ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.label,
    required this.score,
    this.isBold = false,
  });

  final String label;
  final double score;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: isBold ? 15 : 13.5,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
      color: isBold ? AppColors.navy : AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('${score.toStringAsFixed(1)}%', style: style),
        ],
      ),
    );
  }
}
