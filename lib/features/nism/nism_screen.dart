import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

class NismScreen extends StatefulWidget {
  const NismScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<NismScreen> createState() => _NismScreenState();
}

class _NismScreenState extends State<NismScreen> {
  final _certController = TextEditingController(text: 'NISM-VA-2026-8812');
  final _scoreController = TextEditingController(text: '84');

  @override
  void dispose() {
    _certController.dispose();
    _scoreController.dispose();
    super.dispose();
  }

  void _uploadScreenshot() {
    if (!widget.controller.isNismStudyComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Complete the NISM study materials before uploading your exam result.',
          ),
        ),
      );
      return;
    }
    final score = double.tryParse(_scoreController.text.trim());
    if (score == null || score < 0 || score > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid NISM score (0–100).')),
      );
      return;
    }
    widget.controller.submitNismResult(
      fileName: 'nism_va_scorecard.png',
      certificateNumber: _certController.text,
      claimedScore: score,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final submission = widget.controller.nismSubmission;

        return Scaffold(
          appBar: AppBar(
            title: const Text('NISM Study & Exam Result'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'NISM Series V-A Study Materials',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ...widget.controller.nismModules.map(
                (module) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ExpansionTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      leading: Icon(
                        module.isCompleted
                            ? Icons.check_circle_rounded
                            : Icons.menu_book_rounded,
                        color: module.isCompleted
                            ? AppColors.success
                            : AppColors.accentBlue,
                      ),
                      title: Text(
                        module.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${module.durationLabel} • ${module.isCompleted ? 'Completed' : 'Tap to read'}',
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            module.summary,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...module.keyPoints.map(
                          (pt) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 5),
                                  child: Icon(
                                    Icons.circle,
                                    size: 6,
                                    color: AppColors.accentBlue,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    pt,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: module.isCompleted
                                ? AppColors.success
                                : AppColors.navy,
                          ),
                          onPressed: () =>
                              widget.controller.toggleNismModule(module.id),
                          child: Text(
                            module.isCompleted
                                ? 'Completed (Tap to Undo)'
                                : 'Mark Chapter Completed',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload NISM Exam Result Screenshot',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _certController,
                        decoration: const InputDecoration(
                          labelText: 'NISM Enrollment / Certificate No.',
                          prefixIcon: Icon(Icons.confirmation_number_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _scoreController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'NISM Exam Score (%)',
                          prefixIcon: Icon(Icons.percent_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (submission.status != ReviewStatus.approved)
                        ElevatedButton.icon(
                          onPressed: _uploadScreenshot,
                          icon: const Icon(Icons.upload_file_rounded),
                          label: Text(
                            submission.status == ReviewStatus.rejected
                                ? 'Re-upload Result Screenshot'
                                : 'Upload Result Screenshot (S3)',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _NismStatusBanner(submission: submission),
              if (submission.status == ReviewStatus.pending) ...[
                const SizedBox(height: 16),
                Card(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Demo Mode — Simulate Admin NISM Verification',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                ),
                                onPressed: () => widget.controller
                                    .simulateAdminNismVerification(
                                  approve: true,
                                ),
                                child: const Text('Verify Result'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: const BorderSide(
                                    color: AppColors.danger,
                                  ),
                                ),
                                onPressed: () => widget.controller
                                    .simulateAdminNismVerification(
                                  approve: false,
                                ),
                                child: const Text('Reject'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (submission.status == ReviewStatus.approved) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.workspace_premium_rounded),
                  label: const Text(
                    'All Stages Passed! View Interview Ready Certificate',
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _NismStatusBanner extends StatelessWidget {
  const _NismStatusBanner({required this.submission});

  final NismSubmission submission;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon, String title) = switch (submission.status) {
      ReviewStatus.notSubmitted => (
          AppColors.textSecondary,
          Icons.image_not_supported_outlined,
          'No Result Screenshot Uploaded Yet',
        ),
      ReviewStatus.pending => (
          AppColors.warning,
          Icons.hourglass_top_rounded,
          'Submitted — Pending Admin Verification',
        ),
      ReviewStatus.approved => (
          AppColors.success,
          Icons.verified_rounded,
          'NISM Verified (${submission.verifiedScore?.toStringAsFixed(0)}%)',
        ),
      ReviewStatus.rejected => (
          AppColors.danger,
          Icons.cancel_outlined,
          'Verification Rejected — Re-upload Clear Screenshot',
        ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            if (submission.s3Key != null) ...[
              const SizedBox(height: 6),
              Text(
                'S3 Object: ${submission.s3Key}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (submission.reviewerRemarks != null) ...[
              const SizedBox(height: 6),
              Text(
                'Admin Remarks: ${submission.reviewerRemarks}',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
