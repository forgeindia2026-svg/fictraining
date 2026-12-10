import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lesson_thumbnail_banner.dart';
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
  final TextEditingController _searchController = TextEditingController();
  int? _selectedDay; // null = All Days
  String _searchQuery = '';

  TrainingController get controller => widget.controller;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Color> _paletteForIndex(int idx) {
    const palettes = <List<Color>>[
      [Color(0xFF0F172A), Color(0xFF1D4ED8)],
      [Color(0xFF064E3B), Color(0xFF0D9488)],
      [Color(0xFF312E81), Color(0xFF6366F1)],
      [Color(0xFF7C2D12), Color(0xFFEA580C)],
    ];
    return palettes[idx % palettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final bankName = controller.candidate?.bank.name ?? 'HDFC Bank';
    final allLessons = controller.bankPrepModules;
    final visibleLessons = controller.unlockedBankPrepModules;
    final completedCount = allLessons.where((m) => m.isCompleted).length;
    final totalCount = allLessons.length;
    final progress = totalCount == 0 ? 0.0 : completedCount / totalCount;

    final distinctDays =
        visibleLessons.map((m) => m.dayNumber).toSet().toList()..sort();
    if (_selectedDay != null && !distinctDays.contains(_selectedDay)) {
      _selectedDay = null;
    }

    String dayChipLabel(int dayNum) {
      for (final m in visibleLessons) {
        final dt = (m.dayTitle ?? '').trim();
        if (m.dayNumber == dayNum && dt.isNotEmpty) {
          return 'Day $dayNum • $dt';
        }
      }
      return 'Day $dayNum';
    }

    final q = _searchQuery.trim().toLowerCase();
    final filteredLessons = <({StudyModule module, int globalIndex})>[];
    for (var i = 0; i < visibleLessons.length; i++) {
      final m = visibleLessons[i];
      if (_selectedDay != null && m.dayNumber != _selectedDay) continue;
      if (q.isNotEmpty) {
        final haystack =
            '${m.title} ${m.dayTitle ?? ''} day ${m.dayNumber} ${m.summary}'
                .toLowerCase();
        if (!haystack.contains(q)) continue;
      }
      filteredLessons.add((module: m, globalIndex: i));
    }

    // Only show additional learning tracks ONCE they are unlocked (never show locked stages)
    final nismUnlocked = controller.isStageUnlocked(TrainingStage.nism);
    final selfIntroUnlocked =
        controller.isStageUnlocked(TrainingStage.selfIntro);
    final groomingUnlocked =
        controller.isStageUnlocked(TrainingStage.grooming);
    final hasUnlockedExtras =
        nismUnlocked || selfIntroUnlocked || groomingUnlocked;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        // 1. Branded Course Summary Banner
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0B193D), Color(0xFF1E3A8A), Color(0xFF2563EB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E3A8A).withValues(alpha: 0.2),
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
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_library_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$bankName Course Library',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          totalCount == 0
                              ? 'Official video lectures & study PDFs'
                              : '$completedCount of $totalCount lessons completed',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.84),
                            fontSize: 12.5,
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
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${(progress * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF38BDF8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Search Lessons Bar
        TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'Search lessons, videos or PDF topics...',
            hintStyle: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.accentBlue,
                width: 1.4,
              ),
            ),
          ),
        ),

        // 3. Dynamic Day Filter Pills
        if (distinctDays.isNotEmpty) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'Unlocked (${visibleLessons.length})',
                  selected: _selectedDay == null,
                  onTap: () => setState(() => _selectedDay = null),
                ),
                for (final d in distinctDays) ...[
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: dayChipLabel(d),
                    selected: _selectedDay == d,
                    onTap: () => setState(() => _selectedDay = d),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),

        // 4. Visual Course Lessons List (Real Uploaded Videos & PDFs)
        if (allLessons.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.accentBlue.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.video_library_outlined,
                    size: 32,
                    color: AppColors.accentBlue,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'No Study Materials Published Yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your coordinator will publish $bankName video lectures and PDF study guides here.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (controller.isLiveMode) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => controller.refreshFromBackend(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Check for New Lessons'),
                  ),
                ],
              ],
            ),
          )
        else if (filteredLessons.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 36,
                  color: AppColors.textSecondary,
                ),
                SizedBox(height: 8),
                Text(
                  'No matching lessons found',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          )
        else
          ...filteredLessons.map((entry) {
            final module = entry.module;
            final globalIdx = entry.globalIndex;
            final hasVideo = (module.videoUrl ?? '').trim().isNotEmpty;
            final hasPdf = (module.pdfUrl ?? '').trim().isNotEmpty ||
                (!controller.isLiveMode &&
                    (module.pdfTitle ?? '').trim().isNotEmpty);
            final dayTitle = (module.dayTitle ?? '').trim();
            final badgeText = dayTitle.isNotEmpty
                ? 'DAY ${module.dayNumber} • ${dayTitle.toUpperCase()}'
                : 'LESSON ${globalIdx + 1} • DAY ${module.dayNumber}';

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: module.isCompleted
                        ? AppColors.success.withValues(alpha: 0.45)
                        : AppColors.border,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BankPrepScreen(
                        controller: controller,
                        initialModuleIndex: globalIdx,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                        child: LessonThumbnailBanner(
                          height: 152,
                          borderRadius: 13,
                          palette: _paletteForIndex(globalIdx),
                          fallbackIcon: hasVideo
                              ? Icons.play_lesson_rounded
                              : Icons.picture_as_pdf_rounded,
                          topLeftBadge: badgeText,
                          topRightDuration: hasVideo && hasPdf
                              ? 'Video + PDF'
                              : (hasVideo ? 'Video Lecture' : 'PDF Guide'),
                          isCompleted: module.isCompleted,
                          thumbnailUrl: module.thumbnailUrl,
                          videoUrl: module.videoUrl,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    module.title,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navy,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (module.isCompleted)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 13,
                                          color: AppColors.success,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Completed',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.success,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (hasVideo)
                                        const _MediaTag(
                                          icon: Icons.play_circle_fill_rounded,
                                          label: 'Video Lecture',
                                          color: AppColors.accentBlue,
                                        ),
                                      if (hasPdf)
                                        const _MediaTag(
                                          icon: Icons.picture_as_pdf_rounded,
                                          label: 'PDF Notes',
                                          color: Color(0xFFDC2626),
                                        ),
                                      if (module.allDemoQuestions.isNotEmpty)
                                        _MediaTag(
                                          icon: Icons.quiz_rounded,
                                          label: module.allDemoQuestions.length >
                                                  1
                                              ? '${module.allDemoQuestions.length} Quiz Qs'
                                              : 'Quick Check',
                                          color: const Color(0xFF7C3AED),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  module.isCompleted ? 'Review →' : 'Open →',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.accentBlue,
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
            );
          }),

        // 5. Unlocked Additional Modules (Hidden while locked so candidate never sees locked clutter)
        if (hasUnlockedExtras) ...[
          const SizedBox(height: 10),
          const Text(
            'Unlocked Career Modules',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
          if (selfIntroUnlocked)
            _UnlockedModuleTile(
              badge: 'COMMUNICATION',
              title: 'Self-Introduction Script & Pitch',
              statusLabel:
                  controller.isSelfIntroComplete ? 'Completed' : 'In Progress',
              isDone: controller.isSelfIntroComplete,
              icon: Icons.record_voice_over_rounded,
              color: AppColors.accentBlue,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SelfIntroScreen(controller: controller),
                ),
              ),
            ),
          if (groomingUnlocked)
            _UnlockedModuleTile(
              badge: 'PROFESSIONAL GROOMING',
              title: 'Banking Dress Code & Grooming Check',
              statusLabel:
                  controller.isGroomingApproved ? 'Approved' : 'Active Stage',
              isDone: controller.isGroomingApproved,
              icon: Icons.checkroom_rounded,
              color: const Color(0xFFD97706),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GroomingScreen(controller: controller),
                ),
              ),
            ),
          if (nismUnlocked)
            _UnlockedModuleTile(
              badge: 'CERTIFICATION',
              title: 'NISM Series V-A Mutual Fund Study Guide',
              statusLabel: controller.isNismVerified
                  ? 'Verified'
                  : '${controller.nismModules.where((m) => m.isCompleted).length}/${controller.nismModules.length} Chapters',
              isDone: controller.isNismVerified,
              icon: Icons.verified_user_rounded,
              color: AppColors.success,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NismScreen(controller: controller),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentBlue : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: selected ? AppColors.accentBlue : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}

class _MediaTag extends StatelessWidget {
  const _MediaTag({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnlockedModuleTile extends StatelessWidget {
  const _UnlockedModuleTile({
    required this.badge,
    required this.title,
    required this.statusLabel,
    required this.isDone,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String badge;
  final String title;
  final String statusLabel;
  final bool isDone;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: color,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isDone ? AppColors.success : color).withValues(
                      alpha: 0.11,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDone ? AppColors.success : color,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
