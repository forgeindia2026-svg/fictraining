import 'package:fictraining/main.dart';
import 'package:fictraining/models/training_models.dart';
import 'package:fictraining/state/training_controller.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
