import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

class GroomingScreen extends StatefulWidget {
  const GroomingScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<GroomingScreen> createState() => _GroomingScreenState();
}

class _GroomingScreenState extends State<GroomingScreen> {
  bool _isUploading = false;
  double _uploadProgress = 0;

  Future<void> _uploadVideo() async {
    if (widget.controller.checkedGroomingItems.length <
        widget.controller.groomingChecklist.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please confirm all dress-code & grooming checklist items before uploading.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.2;
    });
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() => _uploadProgress = 0.65);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _uploadProgress = 1.0);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    widget.controller.submitGroomingVideo('formal_dresscode_intro.mp4');
    setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final submission = widget.controller.groomingSubmission;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Grooming & Dress Code'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Banking Dress Code Checklist',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Follow all guidelines before recording & uploading your formal introduction video to AWS S3.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...List.generate(
                        widget.controller.groomingChecklist.length,
                        (index) {
                          final checked = widget
                              .controller.checkedGroomingItems
                              .contains(index);
                          return CheckboxListTile(
                            value: checked,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              widget.controller.groomingChecklist[index],
                              style: const TextStyle(fontSize: 13.5),
                            ),
                            onChanged: (_) => widget.controller
                                .toggleGroomingChecklistItem(index),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _StatusCard(submission: submission),
              const SizedBox(height: 16),
              if (_isUploading) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Uploading to AWS S3 via Presigned URL... ${(_uploadProgress * 100).round()}%',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(value: _uploadProgress),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (submission.status != ReviewStatus.approved)
                ElevatedButton.icon(
                  onPressed: _isUploading ? null : _uploadVideo,
                  icon: const Icon(Icons.cloud_upload_rounded),
                  label: Text(
                    submission.status == ReviewStatus.rejected
                        ? 'Re-upload Dress Code Video (S3)'
                        : 'Upload Dress Code Video (S3)',
                  ),
                ),
              if (submission.status == ReviewStatus.pending) ...[
                const SizedBox(height: 18),
                Card(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Demo Mode — Simulate Admin Website Review',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'In production, Admins review this video on the React Admin Website. Use these buttons to test both approval & rejection flows:',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                ),
                                onPressed: () => widget.controller
                                    .simulateAdminGroomingReview(approve: true),
                                child: const Text('Approve (88%)'),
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
                                    .simulateAdminGroomingReview(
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
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Back to Roadmap — NISM Stage Unlocked'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.submission});

  final GroomingSubmission submission;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon, String title) = switch (submission.status) {
      ReviewStatus.notSubmitted => (
          AppColors.textSecondary,
          Icons.videocam_off_outlined,
          'No Video Uploaded Yet',
        ),
      ReviewStatus.pending => (
          AppColors.warning,
          Icons.hourglass_top_rounded,
          'Uploaded — Waiting for Admin Review',
        ),
      ReviewStatus.approved => (
          AppColors.success,
          Icons.verified_rounded,
          'Grooming Approved (${submission.score?.toStringAsFixed(0)}%)',
        ),
      ReviewStatus.rejected => (
          AppColors.danger,
          Icons.error_outline_rounded,
          'Video Rejected — Re-upload Required',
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
              const SizedBox(height: 8),
              Text(
                'S3 Object: ${submission.s3Key}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (submission.reviewerRemarks != null) ...[
              const SizedBox(height: 8),
              Text(
                'Admin Remarks: ${submission.reviewerRemarks}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
