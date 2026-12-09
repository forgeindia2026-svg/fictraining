import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/training_models.dart';
import '../../../state/training_controller.dart';
import '../../assessment/assessment_screen.dart';
import '../../bank_prep/bank_prep_screen.dart';
import '../../certificate/certificate_screen.dart';
import '../../grooming/grooming_screen.dart';
import '../../mock_interview/mock_interview_screen.dart';
import '../../nism/nism_screen.dart';
import '../../self_intro/self_intro_screen.dart';

class HomeOverviewTab extends StatefulWidget {
  const HomeOverviewTab({
    super.key,
    required this.controller,
    required this.onSwitchTab,
  });

  final TrainingController controller;
  final void Function(int tabIndex) onSwitchTab;

  @override
  State<HomeOverviewTab> createState() => _HomeOverviewTabState();
}

class _HomeOverviewTabState extends State<HomeOverviewTab> {
  int _selectedConceptIndex = 0;
  int? _selectedQuizOption;

  TrainingController get controller => widget.controller;
  void onSwitchTab(int tabIndex) => widget.onSwitchTab(tabIndex);

  List<_ConceptTopic> _buildConceptTopics(String bankName) {
    final bankPoints = controller.bankPrepModules
        .expand((m) => m.keyPoints)
        .take(3)
        .toList();
    final nismPoints = controller.nismModules
        .expand((m) => m.keyPoints)
        .take(3)
        .toList();

    return [
      _ConceptTopic(
        tag: 'CORE BANKING',
        title: 'CASA & Retail Deposits',
        accent: const Color(0xFF2563EB),
        icon: Icons.account_balance_wallet_rounded,
        summary:
            'Current Account & Savings Account (CASA) form the lowest-cost stable funds for $bankName.',
        takeaways: bankPoints.isNotEmpty
            ? bankPoints
            : [
                'Savings accounts earn interest and encourage household deposits.',
                'Current accounts serve business cash-flow with zero interest & high limits.',
                'High CASA ratio improves Net Interest Margin (NIM) and branch targets.',
              ],
        stage: TrainingStage.bankPrep,
      ),
      _ConceptTopic(
        tag: 'COMPLIANCE',
        title: 'KYC & AML Norms',
        accent: const Color(0xFF0D9488),
        icon: Icons.verified_user_rounded,
        summary:
            'RBI mandates strict Know Your Customer & Anti-Money Laundering verification at onboarding.',
        takeaways: const [
          'Verify Official Valid Documents (OVD): Aadhaar, PAN, Passport, or Voter ID.',
          'Match customer risk profile (Low / Medium / High) & Periodic Re-KYC.',
          'Flag suspicious cash or rapid layering transfers to compliance officers.',
        ],
        stage: TrainingStage.bankPrep,
      ),
      _ConceptTopic(
        tag: 'WEALTH & NISM',
        title: 'Mutual Funds (Series V-A)',
        accent: const Color(0xFF7C3AED),
        icon: Icons.trending_up_rounded,
        summary:
            'NISM certification qualifies bank officers to distribute SEBI-regulated mutual funds ethically.',
        takeaways: nismPoints.isNotEmpty
            ? nismPoints
            : [
                'NAV = (Market Value of Assets − Liabilities) / Total Units.',
                'SIP enables rupee-cost averaging across Equity, Debt & Hybrid funds.',
                'Always align scheme riskometer with the investor horizon & KYC.',
              ],
        stage: TrainingStage.nism,
      ),
      _ConceptTopic(
        tag: 'HR READINESS',
        title: '60s Branch Pitch',
        accent: const Color(0xFFD97706),
        icon: Icons.record_voice_over_rounded,
        summary:
            'Structured self-introduction & consultative selling mindset win banking HR panels.',
        takeaways: const [
          'Open with Name, Qualification & why you chose retail banking.',
          'Highlight communication clarity, customer empathy & target discipline.',
          'Handle objections with Need-Discovery before pitching a bank product.',
        ],
        stage: TrainingStage.selfIntro,
      ),
    ];
  }

  QuizQuestion? _pickDailyConceptQuestion() {
    for (final m in controller.bankPrepModules) {
      if (m.demoQuestion != null) return m.demoQuestion;
    }
    if (controller.assessmentQuestions.isNotEmpty) {
      return controller.assessmentQuestions.first;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final candidate = controller.candidate!;
    final isReady = controller.readinessStatus == ReadinessStatus.interviewReady;
    final nextStage = _nextActiveStage();

    final allModules = [
      ...controller.bankPrepModules.map(
        (m) => _LessonItem(
          module: m,
          badge: 'DAY ${m.dayNumber} • BANKING',
          accent: const Color(0xFF2563EB),
          stage: TrainingStage.bankPrep,
        ),
      ),
      ...controller.selfIntroGuides.map(
        (m) => _LessonItem(
          module: m.copyWith(isCompleted: controller.isSelfIntroComplete),
          badge: 'SPEAKING STUDIO',
          accent: const Color(0xFF0D9488),
          stage: TrainingStage.selfIntro,
        ),
      ),
      ...controller.nismModules.map(
        (m) => _LessonItem(
          module: m,
          badge: 'NISM SERIES V-A',
          accent: const Color(0xFF7C3AED),
          stage: TrainingStage.nism,
        ),
      ),
    ];

    final completedLessons = allModules.where((x) => x.module.isCompleted).length;
    final totalLessons = allModules.length;
    final concepts = _buildConceptTopics(candidate.bank.name);
    final selectedConcept =
        concepts[_selectedConceptIndex.clamp(0, concepts.length - 1)];
    final dailyQuestion = _pickDailyConceptQuestion();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Hero Learning Progress Card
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
                color: const Color(0xFF1D4ED8).withValues(alpha: 0.28),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned(
                  top: -36,
                  right: -28,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -44,
                  left: -24,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFACC15).withValues(alpha: 0.1),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFFF59E0B)],
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: const Color(0xFF0F172A),
                              child: Text(
                                candidate.fullName.isNotEmpty
                                    ? candidate.fullName[0].toUpperCase()
                                    : 'F',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 19,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back,',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  candidate.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isReady
                                    ? [
                                        const Color(0xFF10B981),
                                        const Color(0xFF059669),
                                      ]
                                    : [
                                        const Color(0xFFF59E0B),
                                        const Color(0xFFEA580C),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isReady ? 'INTERVIEW READY' : 'IN TRAINING',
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
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.account_balance_rounded,
                                color: Color(0xFFFDE68A),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${candidate.bank.name} Recruitment Track',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    candidate.bank.roleTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Overall Completion (${controller.completedStagesCount}/${TrainingStage.values.length} Stages)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(controller.overallProgressFraction * 100).round()}%',
                            style: const TextStyle(
                              color: Color(0xFF67E8F9),
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: controller.overallProgressFraction,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF22D3EE),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Learning Pulse Strip
                      Row(
                        children: [
                          Expanded(
                            child: _HeroStatPill(
                              icon: Icons.menu_book_rounded,
                              label: 'Lessons',
                              value: '$completedLessons / $totalLessons',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroStatPill(
                              icon: Icons.quiz_rounded,
                              label: 'Quiz Best',
                              value: controller.bestAssessmentScore != null
                                  ? '${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
                                  : 'Not Taken',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroStatPill(
                              icon: Icons.psychology_rounded,
                              label: 'AI Mock',
                              value: controller.mockInterviewResult != null
                                  ? '${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                                  : 'Pending',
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
        ),
        const SizedBox(height: 20),

        // 2. Continue Learning Next Step Banner
        _SectionHeader(
          title: 'Continue Learning',
          actionLabel: '7-Stage Map',
          onAction: () => onSwitchTab(1),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.24),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _stageIcon(nextStage),
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'RECOMMENDED NEXT',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _stageTitle(nextStage),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _stageHint(nextStage, candidate.bank.name),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.navy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openStage(context, nextStage),
                child: const Text(
                  'Start',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 3. Banking & NISM Study Modules Carousel (True Learning App Section)
        _SectionHeader(
          title: 'Banking & NISM Lessons',
          actionLabel: 'All Notes',
          onAction: () => onSwitchTab(2),
        ),
        const SizedBox(height: 4),
        const Text(
          'Structured video lessons, study PDFs & practice checks for your bank track.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 184,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: allModules.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final item = allModules[idx];
              return _LessonCarouselCard(
                item: item,
                onTap: () => _openStage(context, item.stage),
              );
            },
          ),
        ),
        const SizedBox(height: 22),

        // 4. Interactive Key Banking Concepts Flashcards
        const Text(
          'Key Banking Concepts',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tap any topic pill to master high-frequency interview concepts.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: concepts.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final topic = concepts[idx];
              final selected = idx == _selectedConceptIndex;
              return ChoiceChip(
                selected: selected,
                onSelected: (_) => setState(() => _selectedConceptIndex = idx),
                avatar: Icon(
                  topic.icon,
                  size: 16,
                  color: selected ? Colors.white : topic.accent,
                ),
                label: Text(
                  topic.title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.navy,
                  ),
                ),
                selectedColor: topic.accent,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: selected ? topic.accent : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selectedConcept.accent.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selectedConcept.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      selectedConcept.tag,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: selectedConcept.accent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: selectedConcept.accent,
                    ),
                    onPressed: () => _openStage(context, selectedConcept.stage),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text(
                      'Study Lesson',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                selectedConcept.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                selectedConcept.summary,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              ...selectedConcept.takeaways.map(
                (point) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: selectedConcept.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          point,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 5. Daily 1-Min Concept Check (Interactive Mini Quiz)
        if (dailyQuestion != null) ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Quick Concept Check',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '1-MIN PRACTICE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dailyQuestion.question,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 12),
                ...List.generate(dailyQuestion.options.length, (optIdx) {
                  final picked = _selectedQuizOption == optIdx;
                  final answered = _selectedQuizOption != null;
                  final isCorrect = optIdx == dailyQuestion.correctIndex;

                  Color borderColor = AppColors.border;
                  Color bgColor = const Color(0xFFF8FAFC);
                  Color textColor = AppColors.textPrimary;

                  if (answered) {
                    if (isCorrect) {
                      borderColor = AppColors.success;
                      bgColor = const Color(0xFFECFDF5);
                      textColor = const Color(0xFF065F46);
                    } else if (picked) {
                      borderColor = AppColors.danger;
                      bgColor = const Color(0xFFFEF2F2);
                      textColor = const Color(0xFF991B1B);
                    }
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedQuizOption = optIdx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                dailyQuestion.options[optIdx],
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: picked || (answered && isCorrect)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: textColor,
                                ),
                              ),
                            ),
                            if (answered && isCorrect)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: AppColors.success,
                              )
                            else if (answered && picked && !isCorrect)
                              const Icon(
                                Icons.cancel_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                if (_selectedQuizOption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _selectedQuizOption == dailyQuestion.correctIndex
                                ? 'Correct! Great banking concept clarity.'
                                : 'Review this topic in Day 1–2 Bank Prep modules.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  _selectedQuizOption ==
                                      dailyQuestion.correctIndex
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedQuizOption = null),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        // 6. Skill Mastery Progress Bars
        const Text(
          'Skills You Are Building',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _SkillProgressRow(
                label: 'Retail Banking & KYC',
                percentText: controller.isBankPrepComplete
                    ? '100%'
                    : '${((controller.bankPrepModules.where((m) => m.isCompleted).length / (controller.bankPrepModules.isEmpty ? 1 : controller.bankPrepModules.length)) * 100).round()}%',
                progress: controller.bankPrepModules.isEmpty
                    ? 0
                    : controller.bankPrepModules
                              .where((m) => m.isCompleted)
                              .length /
                          controller.bankPrepModules.length,
                color: const Color(0xFF2563EB),
              ),
              const SizedBox(height: 12),
              _SkillProgressRow(
                label: 'Regulatory & NISM V-A',
                percentText: controller.isNismVerified
                    ? '100%'
                    : controller.isNismStudyComplete
                    ? '70%'
                    : '${((controller.nismModules.where((m) => m.isCompleted).length / (controller.nismModules.isEmpty ? 1 : controller.nismModules.length)) * 50).round()}%',
                progress: controller.isNismVerified
                    ? 1.0
                    : controller.isNismStudyComplete
                    ? 0.7
                    : controller.nismModules.isEmpty
                    ? 0
                    : (controller.nismModules
                              .where((m) => m.isCompleted)
                              .length /
                          controller.nismModules.length) *
                      0.5,
                color: const Color(0xFF7C3AED),
              ),
              const SizedBox(height: 12),
              _SkillProgressRow(
                label: 'Communication & Pitch',
                percentText: controller.isSelfIntroComplete ? '100%' : '0%',
                progress: controller.isSelfIntroComplete ? 1.0 : 0.0,
                color: const Color(0xFF0D9488),
              ),
              const SizedBox(height: 12),
              _SkillProgressRow(
                label: 'AI Interview Confidence',
                percentText: controller.mockInterviewResult != null
                    ? '${controller.mockInterviewResult!.confidenceScore.toStringAsFixed(0)}%'
                    : '0%',
                progress: controller.mockInterviewResult != null
                    ? (controller.mockInterviewResult!.confidenceScore / 100)
                          .clamp(0.0, 1.0)
                    : 0.0,
                color: const Color(0xFFD97706),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 7. Compact Readiness Scorecard 2x2 Grid
        const Text(
          'Readiness Scorecard',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: [
            _KpiTile(
              icon: Icons.quiz_rounded,
              accent: const Color(0xFF2563EB),
              bgStart: const Color(0xFFEFF6FF),
              bgEnd: const Color(0xFFDBEAFE),
              label: 'Assessment Best',
              value: controller.bestAssessmentScore != null
                  ? '${controller.bestAssessmentScore!.toStringAsFixed(0)}%'
                  : 'Pending',
            ),
            _KpiTile(
              icon: Icons.psychology_rounded,
              accent: const Color(0xFF059669),
              bgStart: const Color(0xFFECFDF5),
              bgEnd: const Color(0xFFD1FAE5),
              label: 'AI Mock Score',
              value: controller.mockInterviewResult != null
                  ? '${controller.mockInterviewResult!.overallScore.toStringAsFixed(0)}%'
                  : 'Pending',
            ),
            _KpiTile(
              icon: Icons.videocam_rounded,
              accent: const Color(0xFFD97706),
              bgStart: const Color(0xFFFFFBEB),
              bgEnd: const Color(0xFFFEF3C7),
              label: 'Grooming Video',
              value: _shortReview(
                controller.groomingSubmission.status,
                controller.groomingSubmission.score,
              ),
            ),
            _KpiTile(
              icon: Icons.verified_user_rounded,
              accent: const Color(0xFF7C3AED),
              bgStart: const Color(0xFFF5F3FF),
              bgEnd: const Color(0xFFEDE9FE),
              label: 'NISM Result',
              value: _shortReview(
                controller.nismSubmission.status,
                controller.nismSubmission.verifiedScore,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // 8. Quick Access Grid
        const Text(
          'Quick Access',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.menu_book_rounded,
                colors: const [Color(0xFF0D9488), Color(0xFF0891B2)],
                title: 'Study Library',
                subtitle: 'Bank & NISM notes',
                onTap: () => onSwitchTab(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.video_call_rounded,
                colors: const [Color(0xFF7C3AED), Color(0xFFDB2777)],
                title: 'AI Interview',
                subtitle: 'Live Voice & Cam',
                onTap: () => onSwitchTab(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.alt_route_rounded,
                colors: const [Color(0xFF2563EB), Color(0xFF4F46E5)],
                title: '7-Stage Map',
                subtitle: 'Track milestones',
                onTap: () => onSwitchTab(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.workspace_premium_rounded,
                colors: const [Color(0xFFD97706), Color(0xFFEA580C)],
                title: 'Certificate',
                subtitle: 'FIC readiness PDF',
                onTap: () => _openStage(context, TrainingStage.certificate),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  TrainingStage _nextActiveStage() {
    for (final stage in TrainingStage.values) {
      if (controller.isStageUnlocked(stage) &&
          !controller.isStageCompleted(stage)) {
        return stage;
      }
    }
    return TrainingStage.certificate;
  }

  IconData _stageIcon(TrainingStage s) => switch (s) {
        TrainingStage.bankPrep => Icons.menu_book_rounded,
        TrainingStage.assessment => Icons.quiz_rounded,
        TrainingStage.selfIntro => Icons.record_voice_over_rounded,
        TrainingStage.mockInterview => Icons.video_call_rounded,
        TrainingStage.grooming => Icons.videocam_rounded,
        TrainingStage.nism => Icons.verified_user_rounded,
        TrainingStage.certificate => Icons.workspace_premium_rounded,
      };

  String _stageTitle(TrainingStage s) => switch (s) {
        TrainingStage.bankPrep => 'Day 1–2 Bank Preparation',
        TrainingStage.assessment => 'Bank Assessment Test',
        TrainingStage.selfIntro => 'Self Introduction Studio',
        TrainingStage.mockInterview => 'Live AI Video Mock Interview',
        TrainingStage.grooming => 'Grooming & Dress Code Video',
        TrainingStage.nism => 'NISM Study & Exam Verification',
        TrainingStage.certificate => 'View FIC Completion Certificate',
      };

  String _stageHint(TrainingStage s, String bankName) => switch (s) {
        TrainingStage.bankPrep => 'Finish Day 1 & Day 2 $bankName modules',
        TrainingStage.assessment => 'Score ≥ 70% to unlock next stage',
        TrainingStage.selfIntro => 'Prepare your 60s banking pitch',
        TrainingStage.mockInterview => 'Speak live with Priya AI HR Panel',
        TrainingStage.grooming => 'Upload formal dress-code clip',
        TrainingStage.nism => 'Upload NISM scorecard for Admin check',
        TrainingStage.certificate => 'Download verified Interview Ready PDF',
      };

  String _shortReview(ReviewStatus status, double? score) {
    switch (status) {
      case ReviewStatus.notSubmitted:
        return 'Not Sent';
      case ReviewStatus.pending:
        return 'In Review';
      case ReviewStatus.approved:
        return score != null ? '${score.toStringAsFixed(0)}%' : 'Approved';
      case ReviewStatus.rejected:
        return 'Retry';
    }
  }

  void _openStage(BuildContext context, TrainingStage stage) {
    final Widget screen = switch (stage) {
      TrainingStage.bankPrep => BankPrepScreen(controller: controller),
      TrainingStage.assessment => AssessmentScreen(controller: controller),
      TrainingStage.selfIntro => SelfIntroScreen(controller: controller),
      TrainingStage.mockInterview =>
        MockInterviewScreen(controller: controller),
      TrainingStage.grooming => GroomingScreen(controller: controller),
      TrainingStage.nism => NismScreen(controller: controller),
      TrainingStage.certificate => CertificateScreen(controller: controller),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _LessonItem {
  const _LessonItem({
    required this.module,
    required this.badge,
    required this.accent,
    required this.stage,
  });

  final StudyModule module;
  final String badge;
  final Color accent;
  final TrainingStage stage;
}

class _ConceptTopic {
  const _ConceptTopic({
    required this.tag,
    required this.title,
    required this.accent,
    required this.icon,
    required this.summary,
    required this.takeaways,
    required this.stage,
  });

  final String tag;
  final String title;
  final Color accent;
  final IconData icon;
  final String summary;
  final List<String> takeaways;
  final TrainingStage stage;
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: const Color(0xFF93C5FD)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: AppColors.accentBlue,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 17),
            ],
          ),
        ),
      ],
    );
  }
}

class _LessonCarouselCard extends StatelessWidget {
  const _LessonCarouselCard({required this.item, required this.onTap});

  final _LessonItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = item.module;
    final hasVideo = (m.videoUrl ?? '').trim().isNotEmpty;
    final hasPdf = (m.pdfUrl ?? '').trim().isNotEmpty;

    return SizedBox(
      width: 242,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: m.isCompleted
                    ? AppColors.success.withValues(alpha: 0.4)
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: item.accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        item.badge,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: item.accent,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (m.isCompleted)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: AppColors.success,
                      )
                    else
                      Text(
                        m.durationLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  m.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  m.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    if (hasVideo)
                      _MiniTag(
                        icon: Icons.play_circle_outline_rounded,
                        label: 'Video',
                        color: item.accent,
                      ),
                    if (hasVideo && hasPdf) const SizedBox(width: 6),
                    if (hasPdf)
                      const _MiniTag(
                        icon: Icons.picture_as_pdf_outlined,
                        label: 'PDF',
                        color: Color(0xFFDC2626),
                      ),
                    const Spacer(),
                    Text(
                      m.isCompleted ? 'Revise →' : 'Learn →',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: item.accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillProgressRow extends StatelessWidget {
  const _SkillProgressRow({
    required this.label,
    required this.percentText,
    required this.progress,
    required this.color,
  });

  final String label;
  final String percentText;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ),
            Text(
              percentText,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.accent,
    required this.bgStart,
    required this.bgEnd,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color accent;
  final Color bgStart;
  final Color bgEnd;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bgStart, bgEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accent.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final List<Color> colors;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.navy,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
