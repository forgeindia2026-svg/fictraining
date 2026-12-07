import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/training_models.dart';
import '../../state/training_controller.dart';

class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> {
  final Map<int, int> _selectedAnswers = {};
  AssessmentAttempt? _latestAttempt;

  void _submit() {
    if (_selectedAnswers.length < widget.controller.assessmentQuestions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please answer all questions before submitting.'),
        ),
      );
      return;
    }
    final attempt = widget.controller.submitAssessment(_selectedAnswers);
    setState(() => _latestAttempt = attempt);
  }

  void _retry() {
    setState(() {
      _selectedAnswers.clear();
      _latestAttempt = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final questions = widget.controller.assessmentQuestions;
    final attempts = widget.controller.assessmentAttempts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bank Assessment Test'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_latestAttempt != null) ...[
            _ResultBanner(
              attempt: _latestAttempt!,
              onRetry: _retry,
              onContinue: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 16),
          ] else if (widget.controller.isAssessmentPassed) ...[
            Card(
              color: AppColors.success.withValues(alpha: 0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.verified_rounded, color: AppColors.success),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Already Passed! Best Score: ${widget.controller.bestAssessmentScore!.toStringAsFixed(0)}%. You may retake to improve your score.',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_latestAttempt == null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _InfoChip(
                      icon: Icons.help_outline_rounded,
                      label: '${questions.length} Questions',
                    ),
                    const _InfoChip(
                      icon: Icons.verified_outlined,
                      label: 'Pass ≥ 70%',
                    ),
                    _InfoChip(
                      icon: Icons.history_rounded,
                      label: 'Attempts: ${attempts.length}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ...List.generate(questions.length, (qIndex) {
              final q = questions[qIndex];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Question ${qIndex + 1} of ${questions.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accentBlue,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          q.question,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(q.options.length, (oIndex) {
                          final selected = _selectedAnswers[qIndex] == oIndex;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                setState(() {
                                  _selectedAnswers[qIndex] = oIndex;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.accentBlue
                                          .withValues(alpha: 0.1)
                                      : AppColors.surfaceBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.accentBlue
                                        : AppColors.border,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      selected
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_off_rounded,
                                      size: 20,
                                      color: selected
                                          ? AppColors.accentBlue
                                          : AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        q.options[oIndex],
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Submit Assessment'),
            ),
          ],
          if (attempts.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Attempt History',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...attempts.reversed.map(
              (a) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      a.passed ? Icons.check_circle : Icons.cancel,
                      color: a.passed ? AppColors.success : AppColors.danger,
                    ),
                    title: Text(
                      'Attempt #${a.attemptNumber} — ${a.scorePercent.toStringAsFixed(0)}%',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${a.correctAnswers}/${a.totalQuestions} correct • ${a.passed ? 'PASSED' : 'FAILED'}',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({
    required this.attempt,
    required this.onRetry,
    required this.onContinue,
  });

  final AssessmentAttempt attempt;
  final VoidCallback onRetry;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final passed = attempt.passed;
    final color = passed ? AppColors.success : AppColors.danger;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              passed ? Icons.emoji_events_rounded : Icons.refresh_rounded,
              color: color,
              size: 52,
            ),
            const SizedBox(height: 10),
            Text(
              passed ? 'Assessment Passed!' : 'Assessment Not Passed',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'You scored ${attempt.scorePercent.toStringAsFixed(0)}% (${attempt.correctAnswers}/${attempt.totalQuestions} correct).',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              passed
                  ? 'Stage 3 (Self Introduction Preparation) is now unlocked.'
                  : 'Minimum 70% required to unlock the next stage. Review your Day 1–2 notes and retry.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            if (passed)
              ElevatedButton.icon(
                onPressed: onContinue,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Continue to Roadmap'),
              )
            else
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.warning,
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Retry Assessment'),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.royalBlue),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
