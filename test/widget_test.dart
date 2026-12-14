import 'dart:convert';
import 'package:fictraining/core/api/fic_api_client.dart';
import 'package:fictraining/main.dart';
import 'package:fictraining/models/training_models.dart';
import 'package:fictraining/state/training_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Candidate logs in and sees HDFC Bank stage roadmap', (
    WidgetTester tester,
  ) async {
    final controller = TrainingController();
    await tester.pumpWidget(FicBankingTrainingApp(controller: controller));

    expect(find.text('FIC Banking Training'), findsOneWidget);
    expect(find.text('Sign In to Training'), findsOneWidget);
    expect(find.text('Explore Demo Preview'), findsNothing);

    controller.login('FIC-HDFC-2026-01', 'hdfc@123');
    await tester.pumpAndSettle();

    expect(find.text('FIC Training'), findsOneWidget);
    expect(find.text('HDFC Bank Recruitment Track'), findsOneWidget);
    expect(find.text('Roadmap'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Interview'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  test('End-to-end gated workflow promotes candidate to Interview Ready', () {
    final controller = TrainingController();
    expect(controller.login('FIC-HDFC-2026-01', 'hdfc@123'), isNull);

    // Stage 1 locked checks
    expect(controller.isStageUnlocked(TrainingStage.bankPrep), isTrue);
    expect(controller.isStageUnlocked(TrainingStage.assessment), isFalse);

    // Complete all Day 1-2 modules
    for (final m in controller.bankPrepModules) {
      controller.toggleBankPrepModule(m.id);
    }
    expect(controller.isStageUnlocked(TrainingStage.assessment), isTrue);

    // Fail assessment first -> Stage 3 remains locked
    final failedAttempt = controller.submitAssessment({
      0: 0,
      1: 0,
      2: 0,
      3: 0,
      4: 0,
    });
    expect(failedAttempt.passed, isFalse);
    expect(controller.isStageUnlocked(TrainingStage.selfIntro), isFalse);

    // Retry and pass assessment -> unlocks Self Intro
    final passedAttempt = controller.submitAssessment({
      0: 1,
      1: 2,
      2: 1,
      3: 2,
      4: 1,
    });
    expect(passedAttempt.passed, isTrue);
    expect(passedAttempt.scorePercent, 100.0);
    expect(controller.isStageUnlocked(TrainingStage.selfIntro), isTrue);

    // Stage 3: Self Intro
    controller.saveSelfIntro(
      'Good morning, I am Arun Kumar, a finance graduate passionate about retail banking and HDFC Bank.',
    );
    expect(controller.isStageUnlocked(TrainingStage.mockInterview), isTrue);

    // Stage 4: Mock Interview
    final mockResult = controller.submitMockInterview({
      'mi1':
          'I want to build a banking career with HDFC Bank helping retail customers achieve financial growth.',
      'mi2':
          'Savings accounts earn interest, current accounts support business transactions, and fixed deposits lock funds for guaranteed returns.',
      'mi3':
          'I listen carefully, apologize, verify details, track the card delivery, and follow up until resolved.',
    });
    expect(mockResult.passed, isTrue);
    expect(controller.isStageUnlocked(TrainingStage.grooming), isTrue);

    // Stage 5: Grooming upload + Admin approval
    controller.submitGroomingVideo('formal_intro.mp4');
    expect(controller.isStageUnlocked(TrainingStage.nism), isFalse);
    controller.simulateAdminGroomingReview(approve: true, score: 90.0);
    expect(controller.isStageUnlocked(TrainingStage.nism), isTrue);

    // Stage 6: NISM study + upload + Admin verification
    for (final m in controller.nismModules) {
      controller.toggleNismModule(m.id);
    }
    controller.submitNismResult(
      fileName: 'nism.png',
      certificateNumber: 'NISM-VA-2026-8812',
      claimedScore: 84.0,
    );
    controller.simulateAdminNismVerification(
      approve: true,
      verifiedScore: 84.0,
    );

    // Stage 7: Interview Ready & Certificate auto-generated
    expect(controller.readinessStatus, ReadinessStatus.interviewReady);
    expect(controller.overallScore, isNotNull);
    expect(controller.overallScore!, greaterThanOrEqualTo(70.0));
    expect(controller.certificate, isNotNull);
    expect(controller.isStageUnlocked(TrainingStage.certificate), isTrue);
  });

  test(
    'Second phone login restores completed modules, watched flags, NISM & grooming checklists from backend',
    () async {
      // Simulated shared cloud database state across two devices
      var serverCompletedIds = <String>[];
      var serverWatchedIds = <String>[];
      var serverNismIds = <String>[];
      var serverGroomingItems = <int>[];

      MockClient createMockClient() {
        return MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode({
                'accessToken': 'jwt-token-123',
                'loginId': '9876543210',
                'fullName': 'Priya K',
                'role': 'CANDIDATE',
              }),
              200,
            );
          }
          if (path.endsWith('/candidate/dashboard')) {
            return http.Response(
              jsonEncode({
                'profile': {
                  'bankPrepCompleted': false,
                  'completedModuleIds': serverCompletedIds.join(','),
                  'watchedModuleIds': serverWatchedIds.join(','),
                  'completedNismModuleIds': serverNismIds.join(','),
                  'checkedGroomingItems': serverGroomingItems.join(','),
                  'user': {
                    'loginId': '9876543210',
                    'fullName': 'Priya K',
                    'email': 'priya@fic.in',
                    'phone': '9876543210',
                  },
                  'bank': {
                    'id': 'bank-1',
                    'name': 'HDFC Bank',
                    'code': 'HDFC',
                    'roleTitle': 'Retail Banking',
                    'description': 'HDFC Track',
                  },
                },
                'assessmentAttempts': <dynamic>[],
              }),
              200,
            );
          }
          if (path.endsWith('/candidate/modules')) {
            final cat = request.url.queryParameters['category'] ?? 'BANK_PREP';
            if (cat == 'SELF_INTRO_GUIDE') {
              return http.Response(jsonEncode(<dynamic>[]), 200);
            }
            return http.Response(
              jsonEncode([
                {'id': 'mod-1', 'dayNumber': 1, 'title': 'Lesson 1', 'contentType': 'VIDEO'},
                {'id': 'mod-2', 'dayNumber': 1, 'title': 'Lesson 2', 'contentType': 'VIDEO'},
                {'id': 'mod-3', 'dayNumber': 2, 'title': 'Lesson 3', 'contentType': 'VIDEO'},
              ]),
              200,
            );
          }
          if (path.endsWith('/candidate/bank-prep/progress')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            serverCompletedIds =
                (body['completedModuleIds'] as List<dynamic>? ?? [])
                    .map((e) => e.toString())
                    .toList();
            serverWatchedIds =
                (body['watchedModuleIds'] as List<dynamic>? ?? [])
                    .map((e) => e.toString())
                    .toList();
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          if (path.endsWith('/candidate/assessment')) {
            return http.Response(
              jsonEncode({
                'totalBankQuestions': 100,
                'questionCount': 2,
                'timerMinutes': 45,
                'passThreshold': 70.0,
                'questions': [
                  {
                    'id': 'aq-1',
                    'question': 'What is KYC?',
                    'options': ['Know Your Credit', 'Know Your Customer', 'Keep Your Cash', 'None'],
                    'correctIndex': 1,
                  },
                  {
                    'id': 'aq-2',
                    'question': 'Who regulates HDFC Bank?',
                    'options': ['SEBI', 'RBI', 'IRDAI', 'NABARD'],
                    'correctIndex': 1,
                  },
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/candidate/stage-checklists')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            serverNismIds =
                (body['completedNismModuleIds'] as List<dynamic>? ?? [])
                    .map((e) => e.toString())
                    .toList();
            serverGroomingItems =
                (body['checkedGroomingItems'] as List<dynamic>? ?? [])
                    .map((e) => (e as num).toInt())
                    .toList();
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{}', 200);
        });
      }

      // Phone 1 logs in, completes mod-1, watches mod-2 video, checks NISM & grooming
      final phone1 = TrainingController(
        apiClient: FicApiClient(
          baseUrl: 'https://example.test/api/v1',
          httpClient: createMockClient(),
        ),
      );
      final loginErr1 = await phone1.loginLive(
        loginId: '9876543210',
        password: 'password123',
      );
      expect(loginErr1, isNull);
      phone1.markBankPrepModuleCompleted('mod-1');
      phone1.markBankPrepVideoWatched('mod-2');
      phone1.toggleNismModule('nism-1');
      phone1.toggleGroomingChecklistItem(1);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Phone 2 installs fresh and logs into the same account
      final phone2 = TrainingController(
        apiClient: FicApiClient(
          baseUrl: 'https://example.test/api/v1',
          httpClient: createMockClient(),
        ),
      );
      final loginErr2 = await phone2.loginLive(
        loginId: '9876543210',
        password: 'password123',
      );
      expect(loginErr2, isNull);

      expect(phone2.bankPrepModules[0].isCompleted, isTrue);
      expect(phone2.bankPrepModules[1].isCompleted, isFalse);
      expect(phone2.isBankPrepVideoWatched('mod-2'), isTrue);
      expect(phone2.unlockedBankPrepModules.length, 2); // Lesson 1 done + Lesson 2 unlocked
      expect(phone2.isBankPrepLessonUnlocked(1), isTrue);
      expect(phone2.isBankPrepLessonUnlocked(2), isFalse);
      expect(phone2.nismModules.firstWhere((m) => m.id == 'nism-1').isCompleted, isTrue);
      expect(phone2.checkedGroomingItems, contains(1));

      // Verify Admin-configured Assessment questions & timer loaded
      expect(phone2.assessmentTimerMinutes, 45);
      expect(phone2.assessmentTotalBankQuestions, 100);
      expect(phone2.assessmentQuestions.length, 2);
      expect(phone2.assessmentQuestions[0].question, 'What is KYC?');
      final assessAttempt = phone2.submitAssessment({0: 1, 1: 1});
      expect(assessAttempt.passed, isTrue);
      expect(assessAttempt.totalQuestions, 2);
    },
  );
}
