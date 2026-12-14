import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../core/api/fic_api_client.dart';
import '../core/storage/session_storage.dart';
import '../models/training_models.dart';

class TrainingController extends ChangeNotifier {
  TrainingController({FicApiClient? apiClient})
    : apiClient = apiClient ?? FicApiClient();

  static const double assessmentPassThreshold = 70.0;
  static const double mockInterviewPassThreshold = 65.0;
  static const double overallReadyThreshold = 70.0;

  static const BankTrack _hdfcBank = BankTrack(
    id: 'bank-hdfc',
    name: 'HDFC Bank',
    code: 'HDFC',
    roleTitle: 'Retail Banking & Relationship Officer Track',
    tagline: 'We Understand Your World — Banking Excellence Program',
  );

  final FicApiClient apiClient;

  bool _isLiveMode = false;
  bool get isLiveMode => _isLiveMode;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  bool _isRestoringSession = false;
  bool get isRestoringSession => _isRestoringSession;

  String? _lastSyncMessage;
  String? get lastSyncMessage => _lastSyncMessage;

  CandidateProfile? _candidate;
  CandidateProfile? get candidate => _candidate;
  bool get isLoggedIn => _candidate != null;

  // Stage 1: Day 1-2 Bank Preparation Modules
  List<StudyModule> _bankPrepModules = _initialBankPrepModules();
  List<StudyModule> get bankPrepModules => List.unmodifiable(_bankPrepModules);
  final Set<String> _completedModuleIds = <String>{};
  final Set<String> _watchedModuleIds = <String>{};
  bool _pendingBankPrepSync = false;
  bool _pendingChecklistsSync = false;

  bool isBankPrepVideoWatched(String moduleId) =>
      _watchedModuleIds.contains(moduleId) ||
      _completedModuleIds.contains(moduleId);

  static Set<String> _parseCsvStringSet(dynamic raw) {
    final out = <String>{};
    if (raw is Iterable) {
      for (final item in raw) {
        final s = item.toString().trim();
        if (s.isNotEmpty) out.add(s);
      }
      return out;
    }
    final text = (raw ?? '').toString().trim();
    if (text.isEmpty) return out;
    for (final part in text.split(',')) {
      final clean = part.trim();
      if (clean.isNotEmpty) out.add(clean);
    }
    return out;
  }

  static Set<int> _parseCsvIntSet(dynamic raw) {
    final out = <int>{};
    for (final token in _parseCsvStringSet(raw)) {
      final parsed = int.tryParse(token);
      if (parsed != null && parsed >= 0) out.add(parsed);
    }
    return out;
  }

  /// Sequential Lesson Unlock:
  /// Lesson 1 (index 0) is always unlocked.
  /// Lesson N (index > 0) unlocks ONLY after Lesson N-1 is completed!
  bool isBankPrepLessonUnlocked(int index) {
    if (index <= 0) return true;
    if (index >= _bankPrepModules.length) return false;
    for (var i = 0; i < index; i++) {
      if (!_bankPrepModules[i].isCompleted) return false;
    }
    return true;
  }

  /// Returns ONLY completed lessons + the single current active lesson (hides unreached future lessons).
  List<StudyModule> get unlockedBankPrepModules {
    final visible = <StudyModule>[];
    for (var i = 0; i < _bankPrepModules.length; i++) {
      if (isBankPrepLessonUnlocked(i)) {
        visible.add(_bankPrepModules[i]);
      } else {
        break;
      }
    }
    return List.unmodifiable(visible);
  }

  String get bankPrepStageLabel {
    final days = _bankPrepModules.map((m) => m.dayNumber).toSet().toList()
      ..sort();
    if (days.isEmpty) return 'Bank Preparation Course';
    if (days.length == 1) return 'Day ${days.first} Bank Preparation';
    return 'Day ${days.first}–${days.last} Bank Preparation';
  }
  bool _serverBankPrepCompleted = false;

  // Stage 2: Assessment (Live PDF/Admin Question Bank + Count + Timer with demo fallback)
  static const List<QuizQuestion> _defaultAssessmentQuestions = [
    QuizQuestion(
      id: 'q1',
      question:
          'What is the primary purpose of KYC (Know Your Customer) norms in Indian banking?',
      options: [
        'To increase loan interest rates',
        'To prevent money laundering and verify customer identity',
        'To waive minimum balance requirements',
        'To replace PAN cards with passbooks',
      ],
      correctIndex: 1,
    ),
    QuizQuestion(
      id: 'q2',
      question:
          'Which account type is best suited for salaried individuals seeking interest on deposits and easy liquidity?',
      options: [
        'Current Account',
        'Fixed Deposit Account',
        'Savings Account',
        'Nostro Account',
      ],
      correctIndex: 2,
    ),
    QuizQuestion(
      id: 'q3',
      question: 'In retail banking, what does CASA ratio measure?',
      options: [
        'Credit Card and Auto Loan Sales',
        'Proportion of Current and Savings Account deposits to total deposits',
        'Cash Available in Branch ATMs',
        'Customer Acquisition Spend Average',
      ],
      correctIndex: 1,
    ),
    QuizQuestion(
      id: 'q4',
      question:
          'Which regulatory body oversees commercial banks like HDFC Bank in India?',
      options: ['SEBI', 'IRDAI', 'Reserve Bank of India (RBI)', 'NABARD'],
      correctIndex: 2,
    ),
    QuizQuestion(
      id: 'q5',
      question:
          'When cross-selling a wealth or insurance product to a bank customer, what must come first?',
      options: [
        'Pushing the highest-commission product immediately',
        'Need-based profiling and suitability assessment',
        'Skipping product risk disclosures',
        'Opening multiple accounts without consent',
      ],
      correctIndex: 1,
    ),
  ];

  List<QuizQuestion> _liveAssessmentQuestions = [];
  int _assessmentTimerMinutes = 0;
  int _assessmentTotalBankQuestions = 0;
  double _assessmentPassThreshold = assessmentPassThreshold;

  List<QuizQuestion> get assessmentQuestions => _liveAssessmentQuestions.isNotEmpty
      ? List.unmodifiable(_liveAssessmentQuestions)
      : _defaultAssessmentQuestions;

  int get assessmentTimerMinutes => _assessmentTimerMinutes;
  int get assessmentTotalBankQuestions => _assessmentTotalBankQuestions > 0
      ? _assessmentTotalBankQuestions
      : assessmentQuestions.length;
  double get activeAssessmentPassThreshold => _assessmentPassThreshold;

  final List<AssessmentAttempt> _assessmentAttempts = [];
  List<AssessmentAttempt> get assessmentAttempts =>
      List.unmodifiable(_assessmentAttempts);

  // Stage 3: Self Introduction
  String _selfIntroScript = '';
  String get selfIntroScript => _selfIntroScript;
  bool _selfIntroCompleted = false;
  List<StudyModule> _selfIntroGuides = [];
  List<StudyModule> get selfIntroGuides => List.unmodifiable(_selfIntroGuides);

  // Stage 4: AI Mock Interview
  final List<MockInterviewPrompt> mockInterviewPrompts = const [
    MockInterviewPrompt(
      id: 'mi1',
      category: 'Self Introduction',
      question:
          'Tell me about yourself and why you want to build a career in retail banking with HDFC Bank.',
      keywords: ['banking', 'customer', 'hdfc', 'career', 'finance', 'growth'],
    ),
    MockInterviewPrompt(
      id: 'mi2',
      category: 'Banking Domain',
      question:
          'How would you explain the difference between a Savings Account, Current Account, and Fixed Deposit to a new customer?',
      keywords: [
        'savings',
        'interest',
        'current',
        'business',
        'fixed',
        'deposit',
      ],
    ),
    MockInterviewPrompt(
      id: 'mi3',
      category: 'Sales & Customer Handling',
      question:
          'A walk-in customer is upset about a delayed debit card delivery. How will you handle the situation professionally?',
      keywords: ['listen', 'apologize', 'verify', 'resolve', 'track', 'follow'],
    ),
  ];

  // Default HDFC Life Q1-Q10 Interview Preparation Bank
  final List<MockInterviewPrompt> hdfcLifeInterviewQa = const [
    MockInterviewPrompt(
      id: 'hdfc-q1',
      category: 'Self Introduction',
      question: 'Tell me about yourself.',
      sampleAnswer:
          'Good morning, sir/madam. My name is [Your Name]. I am from [Your Place]. I have completed my [Degree] at [College Name]. I am a hardworking, quick learner, and self-motivated person. I am interested in building my career in the banking and insurance sector. Thank you.',
      keywords: ['name', 'degree', 'banking', 'insurance', 'career'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q2',
      category: 'HR & Behavioral',
      question: 'Are you a fresher or experienced?',
      sampleAnswer:
          "I am a fresher. I don't have work experience yet, but I am eager to learn new skills. I am confident that I can adapt quickly and perform well in this role.",
      keywords: ['fresher', 'learn', 'adapt', 'confident'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q3',
      category: 'Banking Domain',
      question: 'What is the job role in HDFC Life?',
      sampleAnswer:
          'The job role in HDFC Life is mainly related to selling life insurance products, explaining policies to customers, generating leads, building customer relationships, and achieving sales targets.',
      keywords: ['insurance', 'policies', 'leads', 'customers', 'targets'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q4',
      category: 'Banking Domain',
      question: "What do you know about HDFC Life Smart Achiever's Program?",
      sampleAnswer:
          "HDFC Life Smart Achiever's Program is a career development opportunity that helps candidates build their knowledge and skills in the life insurance industry. It helps improve communication, sales, and customer-handling skills.",
      keywords: ['smart achiever', 'career', 'insurance', 'sales', 'skills'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q5',
      category: 'HR & Behavioral',
      question: 'How are you going to pay the fees?',
      sampleAnswer:
          'My family is supporting me in my career development. I have discussed the program fees with my family, and we are ready to arrange the required amount.',
      keywords: ['family', 'support', 'fees', 'ready'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q6',
      category: 'Sales & Customer Handling',
      question: 'Why are you interested in sales?',
      sampleAnswer:
          'I am interested in sales because I enjoy interacting with people, understanding their needs, and suggesting suitable solutions. Sales will also help me improve my communication and confidence.',
      keywords: ['sales', 'people', 'needs', 'communication', 'confidence'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q7',
      category: 'Sales & Customer Handling',
      question: 'Are you comfortable talking to customers?',
      sampleAnswer:
          'Yes, I am comfortable talking to customers. I can communicate politely, understand their requirements, and explain products clearly.',
      keywords: ['comfortable', 'customers', 'politely', 'requirements'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q8',
      category: 'Sales & Customer Handling',
      question: 'Can you achieve sales targets?',
      sampleAnswer:
          'Yes, I am confident that I can achieve sales targets. I will plan my daily activities, follow up with customers regularly, and work consistently to achieve my goals.',
      keywords: ['targets', 'plan', 'follow up', 'consistently', 'goals'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q9',
      category: 'Banking Domain',
      question: 'Why do you want to join HDFC Life?',
      sampleAnswer:
          'I want to join HDFC Life because it is a well-known life insurance company. It will give me an opportunity to develop my career, improve my skills, gain industry knowledge, and grow professionally.',
      keywords: ['hdfc life', 'insurance', 'career', 'skills', 'grow'],
    ),
    MockInterviewPrompt(
      id: 'hdfc-q10',
      category: 'Banking Domain',
      question: 'What is life insurance?',
      sampleAnswer:
          "Life insurance is a financial protection plan. It provides financial support to the policyholder's family in case of the policyholder's death during the policy period, subject to policy terms and conditions.",
      keywords: ['financial', 'protection', 'policyholder', 'family', 'policy'],
    ),
  ];

  List<MockInterviewPrompt> _liveInterviewQuestions = [];
  List<MockInterviewPrompt> get interviewPrepQuestions =>
      _liveInterviewQuestions.isNotEmpty
      ? List.unmodifiable(_liveInterviewQuestions)
      : hdfcLifeInterviewQa;

  MockInterviewResult? _mockInterviewResult;
  MockInterviewResult? get mockInterviewResult => _mockInterviewResult;

  // Stage 5: Grooming
  final List<String> groomingChecklist = const [
    'Formal attire: Crisp light-colored full-sleeve shirt / formal blazer & trousers or formal Indian wear',
    'Neat hair, clean-shaven or well-trimmed beard, minimal professional accessories',
    'Well-lit plain background with camera at eye level',
    'Clear posture, confident eye contact, and 45–60 second introduction clip',
  ];
  final Set<int> _checkedGroomingItems = {};
  Set<int> get checkedGroomingItems => Set.unmodifiable(_checkedGroomingItems);

  GroomingSubmission _groomingSubmission = const GroomingSubmission();
  GroomingSubmission get groomingSubmission => _groomingSubmission;

  // Stage 6: NISM Study & Result Verification
  List<StudyModule> _nismModules = _initialNismModules();
  List<StudyModule> get nismModules => List.unmodifiable(_nismModules);

  NismSubmission _nismSubmission = const NismSubmission();
  NismSubmission get nismSubmission => _nismSubmission;

  // Stage 7: Certificate
  CertificateData? _certificate;
  CertificateData? get certificate => _certificate;

  // --- Auth (Offline Demo) ---
  String? login(String loginId, String password) {
    final cleanId = loginId.trim().toUpperCase();
    final cleanPwd = password.trim();
    if (cleanId.isEmpty || cleanPwd.isEmpty) {
      return 'Please enter your registered Mobile Number and Password.';
    }
    if (cleanPwd.length < 4) {
      return 'Password must be at least 4 characters.';
    }

    _isLiveMode = false;
    _lastSyncMessage = 'Offline Demo Mode';
    _candidate = CandidateProfile(
      loginId: cleanId,
      fullName: cleanId == 'FIC-HDFC-2026-01'
          ? 'Arun Kumar S'
          : 'FIC Candidate',
      email: 'arun.kumar@fictraining.in',
      phone: '+91 98401 22450',
      bank: _hdfcBank,
    );
    notifyListeners();
    return null;
  }

  // --- Auth (Live Spring Boot Backend) ---
  Future<String?> loginLive({
    required String loginId,
    required String password,
    String? customBaseUrl,
  }) async {
    final cleanId = loginId.trim().toUpperCase();
    final cleanPwd = password.trim();
    if (cleanId.isEmpty || cleanPwd.isEmpty) {
      return 'Please enter your registered Mobile Number and Password.';
    }
    if (customBaseUrl != null && customBaseUrl.trim().isNotEmpty) {
      apiClient.setBaseUrl(customBaseUrl);
    }

    _isSyncing = true;
    notifyListeners();
    try {
      final auth = await apiClient.login(loginId: cleanId, password: cleanPwd);
      final role = (auth['role'] ?? '').toString();
      if (role != 'CANDIDATE') {
        apiClient.clearSession();
        return 'This account ($role) is not a Candidate login. Use a Candidate Login ID.';
      }
      _isLiveMode = true;
      _completedModuleIds.clear();
      _watchedModuleIds.clear();
      _checkedGroomingItems.clear();
      _nismModules = _initialNismModules();
      _pendingBankPrepSync = false;
      _pendingChecklistsSync = false;
      try {
        final saved = await readPersistedSession();
        if (saved != null &&
            (saved['loginId'] ?? '').toString().trim().toUpperCase() ==
                cleanId) {
          if (saved['pendingBankPrepSync'] == true) {
            _pendingBankPrepSync = true;
            _completedModuleIds.addAll(
              _parseCsvStringSet(saved['completedModuleIds']),
            );
            _watchedModuleIds.addAll(
              _parseCsvStringSet(saved['watchedModuleIds']),
            );
          }
          if (saved['pendingChecklistsSync'] == true) {
            _pendingChecklistsSync = true;
            _checkedGroomingItems.addAll(
              _parseCsvIntSet(saved['checkedGroomingItems']),
            );
            final pendingNism = _parseCsvStringSet(
              saved['completedNismModuleIds'],
            );
            _nismModules = _nismModules
                .map(
                  (m) => m.copyWith(isCompleted: pendingNism.contains(m.id)),
                )
                .toList();
          }
        }
      } catch (_) {}
      await refreshFromBackend();
      await _persistActiveSession();
      return null;
    } on ApiException catch (e) {
      apiClient.clearSession();
      _isLiveMode = false;
      if (e.statusCode == 401 || e.statusCode == 403) {
        return 'Invalid Mobile Number or Password. Please verify the credentials created in FIC Admin Portal.';
      }
      return 'Server error (${e.statusCode ?? 'API'}): ${e.message}';
    } catch (e) {
      apiClient.clearSession();
      _isLiveMode = false;
      return 'Could not connect to Spring Boot API (${apiClient.baseUrl}): $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> refreshFromBackend() async {
    if (!_isLiveMode) return;
    _isSyncing = true;
    notifyListeners();
    try {
      final data = await apiClient.fetchDashboard();
      _hydrateFromDashboard(data);
      final profileMap = data['profile'] as Map<String, dynamic>;
      final prepDone = profileMap['bankPrepCompleted'] == true;
      final serverCompleted = _parseCsvStringSet(
        profileMap['completedModuleIds'],
      );
      final serverWatched = _parseCsvStringSet(profileMap['watchedModuleIds']);
      final serverNism = _parseCsvStringSet(
        profileMap['completedNismModuleIds'],
      );
      final serverGrooming = _parseCsvIntSet(
        profileMap['checkedGroomingItems'],
      );

      if (_pendingBankPrepSync) {
        _completedModuleIds.addAll(serverCompleted);
        _watchedModuleIds.addAll(serverWatched);
      } else {
        _completedModuleIds
          ..clear()
          ..addAll(serverCompleted);
        _watchedModuleIds
          ..clear()
          ..addAll(serverWatched);
      }
      _watchedModuleIds.addAll(_completedModuleIds);

      if (_pendingChecklistsSync) {
        _checkedGroomingItems.addAll(serverGrooming);
        _nismModules = _nismModules
            .map(
              (m) => m.copyWith(
                isCompleted:
                    m.isCompleted ||
                    data['latestNismSubmission'] != null ||
                    serverNism.contains(m.id),
              ),
            )
            .toList();
      } else {
        _checkedGroomingItems
          ..clear()
          ..addAll(serverGrooming);
        if (data['latestGroomingSubmission'] != null) {
          for (var i = 0; i < groomingChecklist.length; i++) {
            _checkedGroomingItems.add(i);
          }
        }
        _nismModules = _nismModules
            .map(
              (m) => m.copyWith(
                isCompleted:
                    data['latestNismSubmission'] != null ||
                    serverNism.contains(m.id),
              ),
            )
            .toList();
      }

      try {
        final rawMods = await apiClient.fetchBankPrepModules();
        _serverBankPrepCompleted = prepDone;
        // Live Mode: ALWAYS use real DB rows (zero hardcoded mockup fallback)
        _bankPrepModules = rawMods.map((raw) {
          final m = raw as Map<String, dynamic>;
          final type = (m['contentType'] ?? 'VIDEO').toString().toUpperCase();
          final mediaKey = (m['s3Key'] ?? '').toString();
          final resolvedUrl = mediaKey.isEmpty
              ? null
              : apiClient.resolveMediaUrl(mediaKey);
          final thumbKey = (m['thumbnailS3Key'] ?? '').toString().trim();
          final resolvedThumbUrl = thumbKey.isEmpty
              ? null
              : apiClient.resolveMediaUrl(thumbKey);
          final pdfKey = (m['pdfS3Key'] ?? '').toString().trim();
          final resolvedPdfUrl = pdfKey.isNotEmpty
              ? apiClient.resolveMediaUrl(pdfKey)
              : (type == 'PDF' ? resolvedUrl : null);
          final resolvedVideoUrl = type == 'VIDEO' ? resolvedUrl : null;
          final title = (m['title'] ?? 'Banking Lesson').toString();
          final parsedDemoQuestions = <QuizQuestion>[];
          final rawJson = (m['demoQuestionsJson'] ?? '').toString().trim();
          if (rawJson.isNotEmpty) {
            try {
              final decoded = jsonDecode(rawJson);
              if (decoded is List) {
                for (var qi = 0; qi < decoded.length; qi++) {
                  final item = decoded[qi];
                  if (item is! Map) continue;
                  final qText = (item['question'] ?? '').toString().trim();
                  if (qText.isEmpty) continue;
                  final rawSlots = <String>[
                    (item['optionA'] ?? '').toString().trim(),
                    (item['optionB'] ?? '').toString().trim(),
                    (item['optionC'] ?? '').toString().trim(),
                    (item['optionD'] ?? '').toString().trim(),
                  ];
                  final rawCorrect =
                      (item['correctIndex'] as num?)?.toInt() ?? 0;
                  final compactOpts = <String>[];
                  var mappedCorrect = 0;
                  for (var si = 0; si < rawSlots.length; si++) {
                    if (rawSlots[si].isNotEmpty) {
                      if (si == rawCorrect) {
                        mappedCorrect = compactOpts.length;
                      }
                      compactOpts.add(rawSlots[si]);
                    }
                  }
                  if (compactOpts.length >= 2) {
                    parsedDemoQuestions.add(
                      QuizQuestion(
                        id: 'demo-${m['id'] ?? title}-$qi',
                        question: qText,
                        options: compactOpts,
                        correctIndex: mappedCorrect.clamp(
                          0,
                          compactOpts.length - 1,
                        ),
                      ),
                    );
                  }
                }
              }
            } catch (_) {}
          }

          if (parsedDemoQuestions.isEmpty) {
            final rawQ = (m['demoQuestion'] ?? '').toString().trim();
            if (rawQ.isNotEmpty) {
              final rawSlots = <String>[
                (m['demoOptionA'] ?? '').toString().trim(),
                (m['demoOptionB'] ?? '').toString().trim(),
                (m['demoOptionC'] ?? '').toString().trim(),
                (m['demoOptionD'] ?? '').toString().trim(),
              ];
              final rawIdx = (m['demoCorrectIndex'] as num?)?.toInt() ?? 0;
              final compactOpts = <String>[];
              var mappedCorrect = 0;
              for (var si = 0; si < rawSlots.length; si++) {
                if (rawSlots[si].isNotEmpty) {
                  if (si == rawIdx) {
                    mappedCorrect = compactOpts.length;
                  }
                  compactOpts.add(rawSlots[si]);
                }
              }
              if (compactOpts.length >= 2) {
                parsedDemoQuestions.add(
                  QuizQuestion(
                    id: 'demo-${m['id'] ?? title}',
                    question: rawQ,
                    options: compactOpts,
                    correctIndex: mappedCorrect.clamp(
                      0,
                      compactOpts.length - 1,
                    ),
                  ),
                );
              }
            }
          }
          final QuizQuestion? parsedDemoQ = parsedDemoQuestions.isNotEmpty
              ? parsedDemoQuestions.first
              : null;
          final rawDayTitle = (m['dayTitle'] ?? '').toString().trim();
          final modId = (m['id'] ?? title).toString();
          final modDone = prepDone || _completedModuleIds.contains(modId);
          if (modDone) _completedModuleIds.add(modId);
          return StudyModule(
            id: modId,
            dayNumber: (m['dayNumber'] as num?)?.toInt() ?? 1,
            dayTitle: rawDayTitle.isEmpty ? null : rawDayTitle,
            title: title,
            durationLabel: resolvedVideoUrl != null && resolvedPdfUrl != null
                ? 'Video + PDF'
                : (type == 'VIDEO' ? 'Video Lecture' : 'PDF Study Guide'),
            summary: resolvedVideoUrl != null && resolvedPdfUrl != null
                ? 'Admin-published video lecture & PDF study notes for ${_candidate?.bank.name ?? 'your assigned bank'}.'
                : 'Admin-published ${type == 'VIDEO' ? 'video lecture' : 'PDF study material'} for ${_candidate?.bank.name ?? 'your assigned bank'}.',
            videoUrl: resolvedVideoUrl,
            thumbnailUrl: resolvedThumbUrl,
            pdfTitle: '$title.pdf',
            pdfUrl: resolvedPdfUrl,
            demoQuestion: parsedDemoQ,
            demoQuestions: parsedDemoQuestions,
            keyPoints: const [
              'Watch the full Admin-published lecture or read the attached PDF study guide.',
              'Review the key concepts before taking Stage 2 (Bank Assessment Test).',
            ],
            isCompleted: modDone,
          );
        }).toList();
        final rawIntroGuides = await apiClient.fetchModulesByCategory(
          'SELF_INTRO_GUIDE',
        );
        _selfIntroGuides = rawIntroGuides.map((raw) {
          final m = raw as Map<String, dynamic>;
          final type = (m['contentType'] ?? 'VIDEO').toString().toUpperCase();
          final mediaKey = (m['s3Key'] ?? '').toString();
          final resolvedUrl = mediaKey.isEmpty
              ? null
              : apiClient.resolveMediaUrl(mediaKey);
          final title = (m['title'] ?? 'Self Introduction Guide').toString();
          final introThumbKey = (m['thumbnailS3Key'] ?? '').toString().trim();
          final resolvedIntroThumb = introThumbKey.isEmpty
              ? null
              : apiClient.resolveMediaUrl(introThumbKey);
          final introPdfKey = (m['pdfS3Key'] ?? '').toString().trim();
          final resolvedIntroPdf = introPdfKey.isNotEmpty
              ? apiClient.resolveMediaUrl(introPdfKey)
              : (type == 'PDF' ? resolvedUrl : null);
          return StudyModule(
            id: (m['id'] ?? title).toString(),
            dayNumber: 1,
            title: title,
            durationLabel: type == 'VIDEO' ? 'Trainer Demo Video' : 'PDF Guide',
            summary:
                'Uploaded by your FIC Admin to demonstrate a winning self-introduction.',
            videoUrl: type == 'VIDEO' ? resolvedUrl : null,
            thumbnailUrl: resolvedIntroThumb,
            pdfTitle: '$title.pdf',
            pdfUrl: resolvedIntroPdf,
            keyPoints: const [],
          );
        }).toList();
      } catch (e) {
        _lastSyncMessage = 'Module fetch warning: $e';
      }
      await reloadAssessmentPaper(notify: false);
      if (_pendingBankPrepSync) {
        await _flushBankPrepProgressToServer();
      }
      if (_pendingChecklistsSync) {
        await _flushStageChecklistsToServer();
      }
      _lastSyncMessage = 'Synced with Spring Boot API';
      await _persistActiveSession();
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        logout();
        return;
      }
      _lastSyncMessage = 'Sync warning: $e';
    } catch (e) {
      _lastSyncMessage = 'Sync warning: $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> _persistActiveSession() async {
    final token = apiClient.accessToken;
    final cand = _candidate;
    if (!_isLiveMode || token == null || token.isEmpty || cand == null) return;
    await writePersistedSession({
      'accessToken': token,
      'baseUrl': apiClient.baseUrl,
      'loginId': cand.loginId,
      'fullName': cand.fullName,
      'email': cand.email,
      'phone': cand.phone,
      'bankId': cand.bank.id,
      'bankName': cand.bank.name,
      'bankCode': cand.bank.code,
      'bankRoleTitle': cand.bank.roleTitle,
      'bankTagline': cand.bank.tagline,
      'completedModuleIds': _completedModuleIds.toList(),
      'watchedModuleIds': _watchedModuleIds.toList(),
      'pendingBankPrepSync': _pendingBankPrepSync,
      'completedNismModuleIds': _nismModules
          .where((m) => m.isCompleted)
          .map((m) => m.id)
          .toList(),
      'checkedGroomingItems': _checkedGroomingItems.toList(),
      'pendingChecklistsSync': _pendingChecklistsSync,
    });
  }

  Future<void> restoreSavedSession() async {
    _isRestoringSession = true;
    notifyListeners();
    try {
      final saved = await readPersistedSession();
      if (saved == null) return;
      final token = (saved['accessToken'] ?? '').toString().trim();
      final loginId = (saved['loginId'] ?? '').toString().trim();
      if (token.isEmpty || loginId.isEmpty) return;

      final savedUrl = (saved['baseUrl'] ?? '').toString().trim();
      if (savedUrl.isNotEmpty) {
        apiClient.setBaseUrl(savedUrl);
      }
      apiClient.restoreSessionToken(token);
      _isLiveMode = true;
      _bankPrepModules = [];
      _completedModuleIds
        ..clear()
        ..addAll(_parseCsvStringSet(saved['completedModuleIds']));
      _watchedModuleIds
        ..clear()
        ..addAll(_parseCsvStringSet(saved['watchedModuleIds']))
        ..addAll(_completedModuleIds);
      _pendingBankPrepSync = saved['pendingBankPrepSync'] == true;
      _checkedGroomingItems
        ..clear()
        ..addAll(_parseCsvIntSet(saved['checkedGroomingItems']));
      final savedNism = _parseCsvStringSet(saved['completedNismModuleIds']);
      _nismModules = _initialNismModules()
          .map((m) => m.copyWith(isCompleted: savedNism.contains(m.id)))
          .toList();
      _pendingChecklistsSync = saved['pendingChecklistsSync'] == true;
      _candidate = CandidateProfile(
        loginId: loginId,
        fullName: (saved['fullName'] ?? 'FIC Candidate').toString(),
        email: (saved['email'] ?? '').toString(),
        phone: (saved['phone'] ?? '').toString(),
        bank: BankTrack(
          id: (saved['bankId'] ?? 'bank-hdfc').toString(),
          name: (saved['bankName'] ?? 'HDFC Bank').toString(),
          code: (saved['bankCode'] ?? 'HDFC').toString(),
          roleTitle:
              (saved['bankRoleTitle'] ?? 'Banking Recruitment Track').toString(),
          tagline: (saved['bankTagline'] ?? '').toString(),
        ),
      );
      _isRestoringSession = false;
      notifyListeners();
      // Refresh latest progress/modules silently in background
      await refreshFromBackend();
    } finally {
      if (_isRestoringSession) {
        _isRestoringSession = false;
        notifyListeners();
      }
    }
  }

  void _hydrateFromDashboard(Map<String, dynamic> data) {
    final profile = data['profile'] as Map<String, dynamic>;
    final user = profile['user'] as Map<String, dynamic>;
    final bank = profile['bank'] as Map<String, dynamic>;

    _candidate = CandidateProfile(
      loginId: (user['loginId'] ?? '').toString(),
      fullName: (user['fullName'] ?? 'FIC Candidate').toString(),
      email: (user['email'] ?? '').toString(),
      phone: (user['phone'] ?? '').toString(),
      bank: BankTrack(
        id: (bank['id'] ?? '').toString(),
        name: (bank['name'] ?? 'HDFC Bank').toString(),
        code: (bank['code'] ?? 'HDFC').toString(),
        roleTitle: (bank['roleTitle'] ?? 'Retail Banking Track').toString(),
        tagline: (bank['description'] ?? 'FIC Banking Readiness').toString(),
      ),
    );

    final prepDone = profile['bankPrepCompleted'] == true;
    if (prepDone) {
      _bankPrepModules = _bankPrepModules
          .map((m) => m.copyWith(isCompleted: true))
          .toList();
    }

    final intro = (profile['selfIntroScript'] ?? '').toString();
    if (intro.isNotEmpty) {
      _selfIntroScript = intro;
      _selfIntroCompleted = true;
    }

    _assessmentAttempts.clear();
    final rawAttempts = data['assessmentAttempts'] as List<dynamic>? ?? [];
    for (final raw in rawAttempts) {
      final a = raw as Map<String, dynamic>;
      _assessmentAttempts.add(
        AssessmentAttempt(
          attemptNumber: (a['attemptNumber'] as num).toInt(),
          correctAnswers: (a['correctAnswers'] as num).toInt(),
          totalQuestions: (a['totalQuestions'] as num).toInt(),
          scorePercent: (a['scorePercent'] as num).toDouble(),
          passed: a['passed'] == true,
          submittedAt:
              DateTime.tryParse((a['submittedAt'] ?? '').toString()) ??
              DateTime.now(),
        ),
      );
    }

    final rawMock = data['latestMockInterview'] as Map<String, dynamic>?;
    if (rawMock != null) {
      _mockInterviewResult = _parseMockInterviewFromApi(rawMock);
    }

    final rawGrooming =
        data['latestGroomingSubmission'] as Map<String, dynamic>?;
    if (rawGrooming != null) {
      _groomingSubmission = GroomingSubmission(
        fileName: (rawGrooming['videoS3Key'] ?? '').toString().split('/').last,
        s3Key: rawGrooming['videoS3Key']?.toString(),
        status: _parseReviewStatus(rawGrooming['reviewStatus']?.toString()),
        score: (rawGrooming['score'] as num?)?.toDouble(),
        reviewerRemarks: rawGrooming['reviewerRemarks']?.toString(),
        submittedAt: DateTime.tryParse(
          (rawGrooming['submittedAt'] ?? '').toString(),
        ),
      );
    }

    final rawNism = data['latestNismSubmission'] as Map<String, dynamic>?;
    if (rawNism != null) {
      _nismModules = _nismModules
          .map((m) => m.copyWith(isCompleted: true))
          .toList();
      _nismSubmission = NismSubmission(
        screenshotFileName: (rawNism['screenshotS3Key'] ?? '')
            .toString()
            .split('/')
            .last,
        s3Key: rawNism['screenshotS3Key']?.toString(),
        certificateNumber: rawNism['certificateNo']?.toString(),
        claimedScore: (rawNism['claimedScore'] as num?)?.toDouble(),
        verifiedScore: (rawNism['verifiedScore'] as num?)?.toDouble(),
        status: _parseReviewStatus(rawNism['verificationStatus']?.toString()),
        reviewerRemarks: rawNism['reviewerRemarks']?.toString(),
        submittedAt: DateTime.tryParse(
          (rawNism['submittedAt'] ?? '').toString(),
        ),
      );
    }

    final rawCert = data['certificate'] as Map<String, dynamic>?;
    if (rawCert != null) {
      final code = (rawCert['certificateCode'] ?? '').toString();
      _certificate = CertificateData(
        certificateCode: code,
        candidateName: _candidate!.fullName,
        bankName: _candidate!.bank.name,
        overallScore: (rawCert['finalScore'] as num).toDouble(),
        issuedAt:
            DateTime.tryParse((rawCert['issuedAt'] ?? '').toString()) ??
            DateTime.now(),
        verifyUrl: '${apiClient.baseUrl}/public/certificates/verify/$code',
      );
    }
  }

  MockInterviewResult _parseMockInterviewFromApi(Map<String, dynamic> data) {
    final strengths = <String>[];
    final improvements = <String>[];
    final qEvals = <QuestionEvaluationItem>[];

    final rawAnalysis = data['analysisJson']?.toString();
    if (rawAnalysis != null && rawAnalysis.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAnalysis) as Map<String, dynamic>;
        for (final s in (decoded['strengths'] as List<dynamic>? ?? [])) {
          strengths.add(s.toString());
        }
        for (final imp in (decoded['improvements'] as List<dynamic>? ?? [])) {
          improvements.add(imp.toString());
        }
        for (final item
            in (decoded['questionEvaluations'] as List<dynamic>? ?? [])) {
          final m = item as Map<String, dynamic>;
          qEvals.add(
            QuestionEvaluationItem(
              question: (m['question'] ?? '').toString(),
              candidateAnswer: (m['candidateAnswer'] ?? '').toString(),
              score: (m['score'] as num?)?.toDouble() ?? 0.0,
              critique: (m['critique'] ?? '').toString(),
            ),
          );
        }
      } catch (_) {}
    }

    return MockInterviewResult(
      communicationScore: (data['communicationScore'] as num).toDouble(),
      domainScore: (data['domainScore'] as num).toDouble(),
      confidenceScore: (data['confidenceScore'] as num).toDouble(),
      overallScore: (data['overallScore'] as num).toDouble(),
      passed: data['passed'] == true,
      feedback: (data['feedback'] ?? '').toString(),
      engineLabel: (data['evaluationMode'] ?? 'OLLAMA').toString(),
      completedAt:
          DateTime.tryParse((data['completedAt'] ?? '').toString()) ??
          DateTime.now(),
      strengths: strengths,
      improvements: improvements,
      questionEvaluations: qEvals,
    );
  }

  ReviewStatus _parseReviewStatus(String? raw) {
    switch (raw) {
      case 'PENDING':
        return ReviewStatus.pending;
      case 'APPROVED':
        return ReviewStatus.approved;
      case 'REJECTED':
        return ReviewStatus.rejected;
      default:
        return ReviewStatus.notSubmitted;
    }
  }

  void logout() {
    apiClient.clearSession();
    clearPersistedSession();
    _isLiveMode = false;
    _candidate = null;
    _completedModuleIds.clear();
    _watchedModuleIds.clear();
    _pendingBankPrepSync = false;
    _pendingChecklistsSync = false;
    _bankPrepModules = _initialBankPrepModules();
    _liveAssessmentQuestions = [];
    _assessmentTimerMinutes = 0;
    _assessmentTotalBankQuestions = 0;
    _assessmentPassThreshold = assessmentPassThreshold;
    _assessmentAttempts.clear();
    _selfIntroScript = '';
    _selfIntroCompleted = false;
    _mockInterviewResult = null;
    _checkedGroomingItems.clear();
    _groomingSubmission = const GroomingSubmission();
    _nismModules = _initialNismModules();
    _nismSubmission = const NismSubmission();
    _certificate = null;
    notifyListeners();
  }

  // --- Stage Progression Logic ---
  bool get isBankPrepComplete {
    if (_bankPrepModules.isEmpty) return _serverBankPrepCompleted;
    return _bankPrepModules.every((module) => module.isCompleted);
  }

  double? get bestAssessmentScore {
    if (_assessmentAttempts.isEmpty) return null;
    return _assessmentAttempts
        .map((a) => a.scorePercent)
        .reduce((a, b) => a > b ? a : b);
  }

  bool get isAssessmentPassed =>
      _assessmentAttempts.any((attempt) => attempt.passed);

  bool get isSelfIntroComplete => _selfIntroCompleted;

  bool get isMockInterviewPassed =>
      _mockInterviewResult != null && _mockInterviewResult!.passed;

  bool get isGroomingApproved =>
      _groomingSubmission.status == ReviewStatus.approved;

  bool get isNismStudyComplete =>
      _nismModules.every((module) => module.isCompleted);

  bool get isNismVerified => _nismSubmission.status == ReviewStatus.approved;

  bool isStageCompleted(TrainingStage stage) {
    switch (stage) {
      case TrainingStage.bankPrep:
        return isBankPrepComplete;
      case TrainingStage.assessment:
        return isAssessmentPassed;
      case TrainingStage.selfIntro:
        return isSelfIntroComplete;
      case TrainingStage.mockInterview:
        return isMockInterviewPassed;
      case TrainingStage.grooming:
        return isGroomingApproved;
      case TrainingStage.nism:
        return isNismVerified;
      case TrainingStage.certificate:
        return _certificate != null;
    }
  }

  bool isStageUnlocked(TrainingStage stage) {
    switch (stage) {
      case TrainingStage.bankPrep:
        return true;
      case TrainingStage.assessment:
        return isBankPrepComplete;
      case TrainingStage.selfIntro:
        return isAssessmentPassed;
      case TrainingStage.mockInterview:
        return isSelfIntroComplete;
      case TrainingStage.grooming:
        return isMockInterviewPassed;
      case TrainingStage.nism:
        return isGroomingApproved;
      case TrainingStage.certificate:
        return isNismVerified &&
            readinessStatus == ReadinessStatus.interviewReady;
    }
  }

  int get completedStagesCount {
    var count = 0;
    for (final stage in TrainingStage.values) {
      if (isStageCompleted(stage)) count++;
    }
    return count;
  }

  double get overallProgressFraction =>
      completedStagesCount / TrainingStage.values.length;

  /// Weighted score formula from Blueprint:
  /// 25% Assessment + 30% Mock Interview + 20% Grooming + 25% NISM
  double? get overallScore {
    if (!isAssessmentPassed ||
        !isMockInterviewPassed ||
        !isGroomingApproved ||
        !isNismVerified) {
      return null;
    }
    final assess = bestAssessmentScore ?? 0;
    final mock = _mockInterviewResult?.overallScore ?? 0;
    final grooming = _groomingSubmission.score ?? 0;
    final nism = _nismSubmission.verifiedScore ?? 0;
    return (0.25 * assess) + (0.30 * mock) + (0.20 * grooming) + (0.25 * nism);
  }

  ReadinessStatus get readinessStatus {
    final score = overallScore;
    if (score != null && score >= overallReadyThreshold) {
      return ReadinessStatus.interviewReady;
    }
    return ReadinessStatus.inProgress;
  }

  void _syncAsync(Future<void> Function() action) {
    if (!_isLiveMode) return;
    action()
        .then((_) {
          _lastSyncMessage = 'Synced with Spring Boot API';
          notifyListeners();
        })
        .catchError((Object e) {
          _lastSyncMessage = 'Sync error: $e';
          notifyListeners();
        });
  }

  // --- Stage 1 Actions ---
  Future<void> _flushBankPrepProgressToServer() async {
    if (!_isLiveMode) return;
    _pendingBankPrepSync = true;
    await _persistActiveSession();
    try {
      await apiClient.saveBankPrepProgress(
        completedModuleIds: _completedModuleIds.toList(),
        watchedModuleIds: _watchedModuleIds.toList(),
        allCompleted: isBankPrepComplete,
      );
      _pendingBankPrepSync = false;
      _lastSyncMessage = 'Synced with Spring Boot API';
      await _persistActiveSession();
      notifyListeners();
    } catch (e) {
      _lastSyncMessage = 'Sync queued (offline/waking): $e';
      notifyListeners();
    }
  }

  /// Marks a lesson video as fully watched and syncs across devices immediately.
  void markBankPrepVideoWatched(String moduleId) {
    if (_watchedModuleIds.add(moduleId)) {
      notifyListeners();
      if (_isLiveMode) {
        _flushBankPrepProgressToServer();
      }
    }
  }

  /// Idempotently marks a lesson complete after video/quiz without toggling it off.
  void markBankPrepModuleCompleted(String moduleId) {
    _watchedModuleIds.add(moduleId);
    _completedModuleIds.add(moduleId);
    _bankPrepModules = _bankPrepModules.map((m) {
      if (m.id != moduleId || m.isCompleted) return m;
      return m.copyWith(isCompleted: true);
    }).toList();
    notifyListeners();
    if (_isLiveMode) {
      _flushBankPrepProgressToServer();
    }
  }

  void toggleBankPrepModule(String moduleId) {
    _bankPrepModules = _bankPrepModules.map((m) {
      if (m.id != moduleId) return m;
      final nextDone = !m.isCompleted;
      if (nextDone) {
        _completedModuleIds.add(moduleId);
        _watchedModuleIds.add(moduleId);
      } else {
        _completedModuleIds.remove(moduleId);
      }
      return m.copyWith(isCompleted: nextDone);
    }).toList();
    notifyListeners();
    if (_isLiveMode) {
      _flushBankPrepProgressToServer();
    }
  }

  // --- Stage 2 Actions ---
  Future<void> reloadAssessmentPaper({bool notify = true}) async {
    if (!_isLiveMode) return;
    try {
      final paper = await apiClient.fetchCandidateAssessment();
      _applyAssessmentPaper(paper);
      if (notify) notifyListeners();
    } catch (_) {}
  }

  void _applyAssessmentPaper(Map<String, dynamic> paper) {
    _assessmentTimerMinutes =
        (paper['timerMinutes'] as num?)?.toInt().clamp(0, 600) ?? 0;
    _assessmentTotalBankQuestions =
        (paper['totalBankQuestions'] as num?)?.toInt() ?? 0;
    final pass = (paper['passThreshold'] as num?)?.toDouble();
    if (pass != null && pass > 0) {
      _assessmentPassThreshold = pass;
    }

    final rawList = paper['questions'] as List<dynamic>? ?? [];
    final parsed = <QuizQuestion>[];
    for (var i = 0; i < rawList.length; i++) {
      final raw = rawList[i];
      if (raw is! Map<String, dynamic>) continue;
      final qText = (raw['question'] ?? '').toString().trim();
      final rawOpts = raw['options'] as List<dynamic>? ?? [];
      final opts = rawOpts
          .map((o) => o.toString().trim())
          .where((o) => o.isNotEmpty)
          .toList();
      if (qText.isEmpty || opts.length < 2) continue;
      final corr = ((raw['correctIndex'] as num?)?.toInt() ?? 0).clamp(
        0,
        opts.length - 1,
      );
      parsed.add(
        QuizQuestion(
          id: (raw['id'] ?? 'aq-$i').toString(),
          question: qText,
          options: opts,
          correctIndex: corr,
        ),
      );
    }
    _liveAssessmentQuestions = parsed;
  }

  AssessmentAttempt submitAssessment(Map<int, int> selectedAnswers) {
    final activeQuestions = assessmentQuestions;
    var correct = 0;
    for (var i = 0; i < activeQuestions.length; i++) {
      if (selectedAnswers[i] == activeQuestions[i].correctIndex) {
        correct++;
      }
    }
    final totalCount = activeQuestions.isEmpty ? 1 : activeQuestions.length;
    final percent = (correct / totalCount) * 100.0;
    final passed = percent >= _assessmentPassThreshold;
    final attempt = AssessmentAttempt(
      attemptNumber: _assessmentAttempts.length + 1,
      correctAnswers: correct,
      totalQuestions: totalCount,
      scorePercent: percent,
      passed: passed,
      submittedAt: DateTime.now(),
    );
    _assessmentAttempts.add(attempt);
    notifyListeners();

    _syncAsync(() async {
      await apiClient.submitAssessment(
        correctAnswers: correct,
        totalQuestions: totalCount,
      );
    });
    return attempt;
  }

  // --- Stage 3 Actions ---
  void saveSelfIntro(String script) {
    _selfIntroScript = script.trim();
    _selfIntroCompleted = _selfIntroScript.length >= 40;
    notifyListeners();
    if (_selfIntroCompleted) {
      _syncAsync(() async => await apiClient.saveSelfIntro(_selfIntroScript));
    }
  }

  // --- Stage 4 Actions ---
  Future<({String reply, String engine, int? maxTurns})> fetchNextAiTurn({
    required List<Map<String, String>> history,
    required int turnNumber,
    int maxTurns = 4,
  }) async {
    final bankName = _candidate?.bank.name ?? 'HDFC Bank';
    final firstName = (_candidate?.fullName ?? 'Candidate')
        .split(RegExp(r'\s+'))
        .first;

    if (_isLiveMode) {
      try {
        final data = await apiClient.fetchNextInterviewTurn(
          history: history,
          turnNumber: turnNumber,
          maxTurns: maxTurns,
        );
        final reply = (data['reply'] ?? '').toString().trim();
        final engine = (data['engine'] ?? 'OLLAMA').toString();
        final serverMaxTurns = (data['maxTurns'] as num?)?.toInt();
        if (reply.isNotEmpty) {
          return (reply: reply, engine: engine, maxTurns: serverMaxTurns);
        }
      } catch (_) {}
    }

    final fallback = switch (turnNumber) {
      1 =>
        'Hello $firstName, welcome to your $bankName retail banking interview. Could you introduce yourself and tell me why you want to join $bankName?',
      2 =>
        'Thank you, $firstName. How would you clearly explain the difference between a Savings Account, a Current Account, and a Fixed Deposit to a new customer?',
      3 =>
        'Great. Suppose a walk-in customer at $bankName is upset about a delayed debit card delivery — how would you handle that situation professionally?',
      _ =>
        'One final question, $firstName. Why is RBI KYC compliance important in banking, and why should we select you for this role?',
    };
    return (reply: fallback, engine: 'DEMO_INTERVIEWER', maxTurns: null);
  }

  Future<MockInterviewResult> evaluateConversationalTranscript(
    Map<String, String> qaTranscript, {
    String? recordingUrl,
    List<Map<String, dynamic>>? snapshots,
  }) async {
    if (_isLiveMode) {
      try {
        final data = await apiClient.evaluateMockInterviewWithAi(
          qaTranscript,
          recordingUrl: recordingUrl,
          snapshots: snapshots,
        );
        _mockInterviewResult = _parseMockInterviewFromApi(data);
        _lastSyncMessage = 'Evaluated via ${_mockInterviewResult!.engineLabel}';
        notifyListeners();
        return _mockInterviewResult!;
      } catch (e) {
        _lastSyncMessage = 'AI API fallback: $e';
      }
    }
    final mapped = <String, String>{};
    var idx = 0;
    for (final val in qaTranscript.values) {
      if (idx < mockInterviewPrompts.length) {
        mapped[mockInterviewPrompts[idx].id] = val;
      }
      idx++;
    }
    return submitMockInterview(mapped);
  }

  Future<List<MockInterviewPrompt>> loadAiInterviewQuestions() async {
    if (!_isLiveMode) return mockInterviewPrompts;
    try {
      final data = await apiClient.generateInterviewQuestions();
      final rawList = data['questions'] as List<dynamic>? ?? [];
      final generated = <MockInterviewPrompt>[];
      for (var i = 0; i < rawList.length; i++) {
        final item = rawList[i] as Map<String, dynamic>;
        final qText = (item['question'] ?? '').toString().trim();
        if (qText.isEmpty) continue;
        var sampleAns = (item['sampleAnswer'] ?? '').toString().trim();
        if (sampleAns.isEmpty) {
          final normQ = qText.toLowerCase();
          for (final fallback in hdfcLifeInterviewQa) {
            if (fallback.question.toLowerCase() == normQ) {
              sampleAns = fallback.sampleAnswer ?? '';
              break;
            }
          }
        }
        generated.add(
          MockInterviewPrompt(
            id: (item['id'] ?? 'ai-q${i + 1}').toString(),
            category: (item['category'] ?? 'Banking Interview').toString(),
            question: qText,
            sampleAnswer: sampleAns.isNotEmpty ? sampleAns : null,
            keywords: const [
              'banking',
              'customer',
              'kyc',
              'account',
              'service',
            ],
          ),
        );
      }
      if (generated.isNotEmpty) {
        _liveInterviewQuestions = generated;
        notifyListeners();
        return generated;
      }
    } catch (_) {}
    return hdfcLifeInterviewQa;
  }

  Future<MockInterviewResult> evaluateMockInterviewAsync(
    Map<String, String> responses, {
    List<MockInterviewPrompt>? customPrompts,
  }) async {
    final prompts = customPrompts ?? mockInterviewPrompts;
    if (_isLiveMode) {
      try {
        final qaMap = <String, String>{};
        for (final prompt in prompts) {
          qaMap[prompt.question] = responses[prompt.id] ?? '';
        }
        final data = await apiClient.evaluateMockInterviewWithAi(qaMap);
        _mockInterviewResult = _parseMockInterviewFromApi(data);
        _lastSyncMessage = 'Evaluated via ${_mockInterviewResult!.engineLabel}';
        notifyListeners();
        return _mockInterviewResult!;
      } catch (e) {
        _lastSyncMessage = 'AI API fallback: $e';
      }
    }
    return submitMockInterview(responses);
  }

  MockInterviewResult submitMockInterview(Map<String, String> responses) {
    var totalKeywordHits = 0;
    var totalKeywords = 0;
    var totalWords = 0;

    for (final prompt in mockInterviewPrompts) {
      final answer = (responses[prompt.id] ?? '').toLowerCase();
      final words = answer
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      totalWords += words.length;
      totalKeywords += prompt.keywords.length;
      for (final kw in prompt.keywords) {
        if (answer.contains(kw)) {
          totalKeywordHits++;
        }
      }
    }

    final commScore = (55 + (totalWords.clamp(0, 90) / 90) * 40).clamp(
      40.0,
      96.0,
    );
    final domainScore = (45 + (totalKeywordHits / totalKeywords) * 52).clamp(
      40.0,
      98.0,
    );
    final confidenceScore = (60 + (totalWords.clamp(0, 75) / 75) * 34).clamp(
      45.0,
      95.0,
    );
    final overall =
        (commScore * 0.35) + (domainScore * 0.40) + (confidenceScore * 0.25);
    final passed = overall >= mockInterviewPassThreshold;

    final feedback = passed
        ? 'Strong structured banking responses with clear customer-first mindset. Ready for Grooming stage.'
        : 'Add more banking terminology (KYC, CASA, need-based selling) and elaborate your answers before retrying.';

    _mockInterviewResult = MockInterviewResult(
      communicationScore: commScore,
      domainScore: domainScore,
      confidenceScore: confidenceScore,
      overallScore: overall,
      passed: passed,
      feedback: feedback,
      engineLabel: 'Phase-1 Rubric Evaluator (Ollama Local AI Ready)',
      completedAt: DateTime.now(),
    );
    notifyListeners();

    _syncAsync(() async {
      await apiClient.submitMockInterview(
        communicationScore: commScore,
        domainScore: domainScore,
        confidenceScore: confidenceScore,
        feedback: feedback,
      );
    });
    return _mockInterviewResult!;
  }

  Future<void> _flushStageChecklistsToServer() async {
    if (!_isLiveMode) return;
    _pendingChecklistsSync = true;
    await _persistActiveSession();
    try {
      await apiClient.saveStageChecklists(
        completedNismModuleIds: _nismModules
            .where((m) => m.isCompleted)
            .map((m) => m.id)
            .toList(),
        checkedGroomingItems: _checkedGroomingItems.toList(),
      );
      _pendingChecklistsSync = false;
      _lastSyncMessage = 'Synced with Spring Boot API';
      await _persistActiveSession();
      notifyListeners();
    } catch (e) {
      _lastSyncMessage = 'Checklist sync queued: $e';
      notifyListeners();
    }
  }

  // --- Stage 5 Actions ---
  void toggleGroomingChecklistItem(int index) {
    if (_checkedGroomingItems.contains(index)) {
      _checkedGroomingItems.remove(index);
    } else {
      _checkedGroomingItems.add(index);
    }
    notifyListeners();
    if (_isLiveMode) {
      _flushStageChecklistsToServer();
    }
  }

  void submitGroomingVideo(String fileName) {
    final cid = _candidate?.loginId ?? 'CANDIDATE';
    final fallbackKey = 'candidates/$cid/grooming/$fileName';
    _groomingSubmission = GroomingSubmission(
      fileName: fileName,
      s3Key: fallbackKey,
      status: ReviewStatus.pending,
      submittedAt: DateTime.now(),
    );
    notifyListeners();

    _syncAsync(() async {
      final presigned = await apiClient.requestPresignedUpload(
        category: 'grooming',
        fileName: fileName,
      );
      final s3Key = (presigned['s3Key'] ?? fallbackKey).toString();
      await apiClient.submitGroomingVideo(s3Key);
      _groomingSubmission = GroomingSubmission(
        fileName: fileName,
        s3Key: s3Key,
        status: ReviewStatus.pending,
        submittedAt: DateTime.now(),
      );
    });
  }

  void simulateAdminGroomingReview({
    required bool approve,
    double score = 88.0,
    String? remarks,
  }) {
    _groomingSubmission = GroomingSubmission(
      fileName: _groomingSubmission.fileName ?? 'dress_code_intro.mp4',
      s3Key: _groomingSubmission.s3Key,
      status: approve ? ReviewStatus.approved : ReviewStatus.rejected,
      score: approve ? score : null,
      reviewerRemarks:
          remarks ??
          (approve
              ? 'Formal banking attire, posture, and lighting approved by Admin.'
              : 'Please re-record in formal blazer/shirt with better front lighting.'),
      submittedAt: _groomingSubmission.submittedAt ?? DateTime.now(),
    );
    notifyListeners();
  }

  // --- Stage 6 Actions ---
  void toggleNismModule(String moduleId) {
    _nismModules = _nismModules
        .map(
          (m) => m.id == moduleId ? m.copyWith(isCompleted: !m.isCompleted) : m,
        )
        .toList();
    notifyListeners();
    if (_isLiveMode) {
      _flushStageChecklistsToServer();
    }
  }

  void submitNismResult({
    required String fileName,
    required String certificateNumber,
    required double claimedScore,
  }) {
    final cid = _candidate?.loginId ?? 'CANDIDATE';
    final fallbackKey = 'candidates/$cid/nism/$fileName';
    _nismSubmission = NismSubmission(
      screenshotFileName: fileName,
      s3Key: fallbackKey,
      certificateNumber: certificateNumber.trim(),
      claimedScore: claimedScore,
      status: ReviewStatus.pending,
      submittedAt: DateTime.now(),
    );
    notifyListeners();

    _syncAsync(() async {
      final presigned = await apiClient.requestPresignedUpload(
        category: 'nism',
        fileName: fileName,
      );
      final s3Key = (presigned['s3Key'] ?? fallbackKey).toString();
      await apiClient.submitNismResult(
        screenshotS3Key: s3Key,
        certificateNo: certificateNumber.trim(),
        claimedScore: claimedScore,
      );
      _nismSubmission = NismSubmission(
        screenshotFileName: fileName,
        s3Key: s3Key,
        certificateNumber: certificateNumber.trim(),
        claimedScore: claimedScore,
        status: ReviewStatus.pending,
        submittedAt: DateTime.now(),
      );
    });
  }

  void simulateAdminNismVerification({
    required bool approve,
    double? verifiedScore,
    String? remarks,
  }) {
    final scoreToUse = verifiedScore ?? _nismSubmission.claimedScore ?? 82.0;
    _nismSubmission = NismSubmission(
      screenshotFileName:
          _nismSubmission.screenshotFileName ?? 'nism_result_screenshot.png',
      s3Key: _nismSubmission.s3Key,
      certificateNumber:
          _nismSubmission.certificateNumber ?? 'NISM-VA-2026-8812',
      claimedScore: _nismSubmission.claimedScore,
      verifiedScore: approve ? scoreToUse : null,
      status: approve ? ReviewStatus.approved : ReviewStatus.rejected,
      reviewerRemarks:
          remarks ??
          (approve
              ? 'NISM scorecard verified successfully by Admin.'
              : 'Screenshot blurred — please upload a clear NISM result sheet.'),
      submittedAt: _nismSubmission.submittedAt ?? DateTime.now(),
    );
    _maybeGenerateCertificate();
    notifyListeners();
  }

  void _maybeGenerateCertificate() {
    final score = overallScore;
    if (score != null &&
        score >= overallReadyThreshold &&
        _candidate != null &&
        _certificate == null) {
      final code = 'FIC-${_candidate!.bank.code}-2026-00482';
      _certificate = CertificateData(
        certificateCode: code,
        candidateName: _candidate!.fullName,
        bankName: _candidate!.bank.name,
        overallScore: score,
        issuedAt: DateTime.now(),
        verifyUrl: '${apiClient.baseUrl}/public/certificates/verify/$code',
      );
    }
  }

  static const String _sampleBankingVideoUrl =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4';

  static List<StudyModule> _initialBankPrepModules() => const [
    StudyModule(
      id: 'bp-1',
      dayNumber: 1,
      title: 'HDFC Bank Overview & Retail Banking Products',
      durationLabel: '25 mins',
      summary:
          'Understand HDFC Bank’s market positioning, core retail deposit accounts (Savings, Current, FD/RD), and CASA fundamentals.',
      videoUrl: _sampleBankingVideoUrl,
      pdfTitle: 'HDFC_Day1_Retail_Products_Notes.pdf',
      keyPoints: [
        'Savings vs Current Account eligibility & minimum balance rules',
        'CASA ratio significance for bank profitability',
        'Digital banking channels: NetBanking, PayZapp, SmartHub',
      ],
    ),
    StudyModule(
      id: 'bp-2',
      dayNumber: 1,
      title: 'KYC, AML & RBI Compliance Essentials',
      durationLabel: '20 mins',
      summary:
          'Master mandatory KYC documentation, customer due diligence, and RBI ethical selling guidelines.',
      videoUrl: _sampleBankingVideoUrl,
      pdfTitle: 'HDFC_Day1_KYC_AML_RBI_Guide.pdf',
      keyPoints: [
        'Officially Valid Documents (OVD): Aadhaar, PAN, Passport, Driving License',
        'Anti-Money Laundering (AML) red flags & reporting duties',
        'Zero mis-selling policy and transparent fee disclosure',
      ],
    ),
    StudyModule(
      id: 'bp-3',
      dayNumber: 2,
      title: 'Asset Products: Personal, Home & Auto Loans',
      durationLabel: '30 mins',
      summary:
          'Learn loan eligibility, CIBIL score thresholds, EMI calculation basics, and cross-selling wealth products.',
      videoUrl: _sampleBankingVideoUrl,
      pdfTitle: 'HDFC_Day2_Retail_Loans_Handbook.pdf',
      keyPoints: [
        'Credit underwriting basics: Income, FOIR, and CIBIL score (750+)',
        'Need-based cross-selling of Insurance & Mutual Funds',
        'Handling walk-in customer objections calmly and accurately',
      ],
    ),
    StudyModule(
      id: 'bp-4',
      dayNumber: 2,
      title: 'Branch Operations & Customer Service Etiquette',
      durationLabel: '20 mins',
      summary:
          'Daily branch workflows, TAT commitments, escalation matrix, and building long-term customer trust.',
      videoUrl: _sampleBankingVideoUrl,
      pdfTitle: 'HDFC_Day2_Branch_Operations_SOP.pdf',
      keyPoints: [
        'First-contact resolution (FCR) and Turnaround Time (TAT)',
        'Professional greeting, active listening, and follow-up discipline',
        'Preparing for the Day-2 Bank Assessment Test (70% pass mark)',
      ],
    ),
  ];

  static List<StudyModule> _initialNismModules() => const [
    StudyModule(
      id: 'nism-1',
      dayNumber: 1,
      title: 'NISM Series V-A: Mutual Fund Structure & SEBI Role',
      durationLabel: '35 mins',
      summary:
          'Three-tier structure of Mutual Funds (Sponsor, Trustees, AMC) and SEBI investor protection framework.',
      keyPoints: [
        'Role of AMFI and ARN registration for banking distributors',
        'Open-ended vs Close-ended schemes and NAV calculation',
        'Expense ratio, exit loads, and cut-off timings',
      ],
    ),
    StudyModule(
      id: 'nism-2',
      dayNumber: 2,
      title: 'Risk-Return Profiling, SIP & Taxation Basics',
      durationLabel: '30 mins',
      summary:
          'Matching equity, debt, and hybrid schemes to customer risk profiles and exam mock pointers.',
      keyPoints: [
        'Riskometer levels (Low to Very High) and asset allocation',
        'SIP rupee-cost averaging, SWP, and STP mechanisms',
        'NISM Exam pass criteria: 50% minimum (no negative marking for Series V-A)',
      ],
    ),
  ];
}
