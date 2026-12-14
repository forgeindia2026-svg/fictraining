import 'dart:async';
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
  int _currentIndex = 0;
  bool _loadingPaper = false;
  Timer? _countdownTimer;
  int? _remainingSeconds;

  @override
  void initState() {
    super.initState();
    _initPaperAndTimer();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _initPaperAndTimer() async {
    if (widget.controller.isLiveMode) {
      setState(() => _loadingPaper = true);
      await widget.controller.reloadAssessmentPaper();
      if (!mounted) return;
      setState(() => _loadingPaper = false);
    }
    _startTimerIfConfigured();
  }

  void _startTimerIfConfigured() {
    _countdownTimer?.cancel();
    final mins = widget.controller.assessmentTimerMinutes;
    if (mins <= 0) {
      setState(() => _remainingSeconds = null);
      return;
    }
    setState(() => _remainingSeconds = mins * 60);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _latestAttempt != null) {
        t.cancel();
        return;
      }
      final rem = _remainingSeconds ?? 0;
      if (rem <= 1) {
        t.cancel();
        setState(() => _remainingSeconds = 0);
        _submit(autoFromTimer: true);
      } else {
        setState(() => _remainingSeconds = rem - 1);
      }
    });
  }

  String _formatClock(int totalSec) {
    final hours = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    final secs = totalSec % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:${two(mins)}:${two(secs)}';
    return '${two(mins)}:${two(secs)}';
  }

  Future<void> _submit({bool autoFromTimer = false}) async {
    final questions = widget.controller.assessmentQuestions;
    if (!autoFromTimer && _selectedAnswers.length < questions.length) {
      final unanswered = questions.length - _selectedAnswers.length;
      final firstMissing = List.generate(questions.length, (i) => i)
          .firstWhere((i) => !_selectedAnswers.containsKey(i), orElse: () => 0);

      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unanswered Questions'),
          content: Text(
            'You have $unanswered unanswered question${unanswered == 1 ? '' : 's'}. Review them first or submit now?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop(false);
                setState(() => _currentIndex = firstMissing);
              },
              child: Text('Go to Q${firstMissing + 1}'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Submit Anyway'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }

    _countdownTimer?.cancel();
    final attempt = widget.controller.submitAssessment(_selectedAnswers);
    setState(() => _latestAttempt = attempt);

    if (autoFromTimer && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Time's up! Your assessment was submitted automatically."),
          backgroundColor: AppColors.warning,
        ),
      );
    }
  }

  Future<void> _retry() async {
    _countdownTimer?.cancel();
    setState(() {
      _selectedAnswers.clear();
      _latestAttempt = null;
      _currentIndex = 0;
    });
    await _initPaperAndTimer();
  }

  void _openQuestionNavigator(List<QuizQuestion> questions) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.85,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Questions (${_selectedAnswers.length}/${questions.length} Answered)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollCtrl,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: questions.length,
                      itemBuilder: (_, i) {
                        final answered = _selectedAnswers.containsKey(i);
                        final isCurrent = i == _currentIndex;
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            setState(() => _currentIndex = i);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: answered
                                  ? AppColors.success.withValues(alpha: 0.16)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isCurrent
                                    ? AppColors.accentBlue
                                    : answered
                                        ? AppColors.success
                                        : AppColors.border,
                                width: isCurrent ? 2.2 : 1.1,
                              ),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: isCurrent
                                    ? AppColors.accentBlue
                                    : answered
                                        ? AppColors.success
                                        : AppColors.navy,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final questions = widget.controller.assessmentQuestions;
        final attempts = widget.controller.assessmentAttempts;
        final safeIndex = questions.isEmpty
            ? 0
            : _currentIndex.clamp(0, questions.length - 1);
        final timerSec = _remainingSeconds;
        final timerColor = timerSec == null
            ? AppColors.royalBlue
            : timerSec <= 60
                ? AppColors.danger
                : timerSec <= 300
                    ? AppColors.warning
                    : AppColors.accentBlue;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Bank Assessment Test'),
            actions: [
              if (timerSec != null && _latestAttempt == null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: timerColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: timerColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined, size: 16, color: timerColor),
                          const SizedBox(width: 5),
                          Text(
                            _formatClock(timerSec),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: timerColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: _loadingPaper
              ? const Center(child: CircularProgressIndicator())
              : _latestAttempt != null
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _ResultBanner(
                          attempt: _latestAttempt!,
                          passThreshold:
                              widget.controller.activeAssessmentPassThreshold,
                          onRetry: _retry,
                          onContinue: () => Navigator.of(context).pop(),
                        ),
                        if (attempts.isNotEmpty) ...[
                          const SizedBox(height: 20),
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
                                    a.passed
                                        ? Icons.check_circle
                                        : Icons.cancel,
                                    color: a.passed
                                        ? AppColors.success
                                        : AppColors.danger,
                                  ),
                                  title: Text(
                                    'Attempt #${a.attemptNumber} — ${a.scorePercent.toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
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
                    )
                  : Column(
                      children: [
                        // Top Exam Meta & Progress Bar
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              bottom: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _InfoChip(
                                    icon: Icons.help_outline_rounded,
                                    label:
                                        'Q ${safeIndex + 1} / ${questions.length}',
                                  ),
                                  const SizedBox(width: 14),
                                  _InfoChip(
                                    icon: Icons.check_circle_outline_rounded,
                                    label:
                                        'Answered: ${_selectedAnswers.length}/${questions.length}',
                                  ),
                                  const Spacer(),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () =>
                                        _openQuestionNavigator(questions),
                                    icon: const Icon(
                                      Icons.grid_view_rounded,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'All Qs',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: questions.isEmpty
                                      ? 0
                                      : _selectedAnswers.length /
                                            questions.length,
                                  minHeight: 6,
                                  backgroundColor: AppColors.border,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        AppColors.accentBlue,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Scrollable Active Question
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (widget.controller.isAssessmentPassed)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.verified_rounded,
                                        color: AppColors.success,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Already Passed! Best Score: ${widget.controller.bestAssessmentScore!.toStringAsFixed(0)}%. You may retake to improve your score.',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (questions.isNotEmpty)
                                _QuestionCard(
                                  questionNumber: safeIndex + 1,
                                  totalQuestions: questions.length,
                                  question: questions[safeIndex],
                                  selectedIndex: _selectedAnswers[safeIndex],
                                  onSelect: (optIdx) {
                                    setState(() {
                                      _selectedAnswers[safeIndex] = optIdx;
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),

                        // Sticky Bottom Navigation & Submit Bar
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: SafeArea(
                            top: false,
                            child: Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: safeIndex > 0
                                        ? () => setState(
                                            () => _currentIndex = safeIndex - 1,
                                          )
                                        : null,
                                    icon: const Icon(Icons.arrow_back_rounded),
                                    label: const Text('Previous'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if (safeIndex < questions.length - 1)
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => setState(
                                        () => _currentIndex = safeIndex + 1,
                                      ),
                                      icon: const Icon(
                                        Icons.arrow_forward_rounded,
                                      ),
                                      label: const Text('Next'),
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.success,
                                      ),
                                      onPressed: () => _submit(),
                                      icon: const Icon(Icons.send_rounded),
                                      label: const Text('Submit Exam'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
        );
      },
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.questionNumber,
    required this.totalQuestions,
    required this.question,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int questionNumber;
  final int totalQuestions;
  final QuizQuestion question;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Question $questionNumber of $totalQuestions',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.accentBlue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              question.question,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ...List.generate(question.options.length, (oIndex) {
              final selected = selectedIndex == oIndex;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelect(oIndex),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.accentBlue.withValues(alpha: 0.1)
                          : AppColors.surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? AppColors.accentBlue
                            : AppColors.border,
                        width: selected ? 1.6 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected
                                ? AppColors.accentBlue
                                : Colors.white,
                            border: Border.all(
                              color: selected
                                  ? AppColors.accentBlue
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            String.fromCharCode(65 + oIndex),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: selected ? Colors.white : AppColors.navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            question.options[oIndex],
                            style: TextStyle(
                              fontSize: 14,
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
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({
    required this.attempt,
    required this.passThreshold,
    required this.onRetry,
    required this.onContinue,
  });

  final AssessmentAttempt attempt;
  final double passThreshold;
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
                  : 'Minimum ${passThreshold.toStringAsFixed(0)}% required to unlock the next stage. Review your notes and retry.',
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
