enum TrainingStage {
  bankPrep,
  assessment,
  selfIntro,
  mockInterview,
  grooming,
  nism,
  certificate,
}

enum ReviewStatus {
  notSubmitted,
  pending,
  approved,
  rejected,
}

enum ReadinessStatus {
  inProgress,
  interviewReady,
}

class BankTrack {
  const BankTrack({
    required this.id,
    required this.name,
    required this.code,
    required this.roleTitle,
    required this.tagline,
  });

  final String id;
  final String name;
  final String code;
  final String roleTitle;
  final String tagline;
}

class CandidateProfile {
  const CandidateProfile({
    required this.loginId,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.bank,
  });

  final String loginId;
  final String fullName;
  final String email;
  final String phone;
  final BankTrack bank;
}

class StudyModule {
  const StudyModule({
    required this.id,
    required this.dayNumber,
    this.dayTitle,
    required this.title,
    required this.durationLabel,
    required this.summary,
    required this.keyPoints,
    this.videoUrl,
    this.thumbnailUrl,
    this.pdfTitle,
    this.pdfUrl,
    this.demoQuestion,
    this.demoQuestions = const [],
    this.isCompleted = false,
  });

  final String id;
  final int dayNumber;
  final String? dayTitle;
  final String title;
  final String durationLabel;
  final String summary;
  final List<String> keyPoints;
  final String? videoUrl;
  final String? thumbnailUrl;
  final String? pdfTitle;
  final String? pdfUrl;
  final QuizQuestion? demoQuestion;
  final List<QuizQuestion> demoQuestions;
  final bool isCompleted;

  List<QuizQuestion> get allDemoQuestions {
    if (demoQuestions.isNotEmpty) return demoQuestions;
    if (demoQuestion != null) return [demoQuestion!];
    return const [];
  }

  StudyModule copyWith({
    bool? isCompleted,
    String? dayTitle,
    String? videoUrl,
    String? thumbnailUrl,
    String? pdfUrl,
    QuizQuestion? demoQuestion,
    List<QuizQuestion>? demoQuestions,
  }) {
    return StudyModule(
      id: id,
      dayNumber: dayNumber,
      dayTitle: dayTitle ?? this.dayTitle,
      title: title,
      durationLabel: durationLabel,
      summary: summary,
      keyPoints: keyPoints,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      pdfTitle: pdfTitle,
      pdfUrl: pdfUrl ?? this.pdfUrl,
      demoQuestion: demoQuestion ?? this.demoQuestion,
      demoQuestions: demoQuestions ?? this.demoQuestions,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
  });

  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
}

class AssessmentAttempt {
  const AssessmentAttempt({
    required this.attemptNumber,
    required this.correctAnswers,
    required this.totalQuestions,
    required this.scorePercent,
    required this.passed,
    required this.submittedAt,
  });

  final int attemptNumber;
  final int correctAnswers;
  final int totalQuestions;
  final double scorePercent;
  final bool passed;
  final DateTime submittedAt;
}

class MockInterviewPrompt {
  const MockInterviewPrompt({
    required this.id,
    required this.category,
    required this.question,
    required this.keywords,
    this.sampleAnswer,
  });

  final String id;
  final String category;
  final String question;
  final List<String> keywords;
  final String? sampleAnswer;
}

class QuestionEvaluationItem {
  const QuestionEvaluationItem({
    required this.question,
    required this.candidateAnswer,
    required this.score,
    required this.critique,
  });

  final String question;
  final String candidateAnswer;
  final double score;
  final String critique;
}

class MockInterviewResult {
  const MockInterviewResult({
    required this.communicationScore,
    required this.domainScore,
    required this.confidenceScore,
    required this.overallScore,
    required this.passed,
    required this.feedback,
    required this.engineLabel,
    required this.completedAt,
    this.strengths = const [],
    this.improvements = const [],
    this.questionEvaluations = const [],
  });

  final double communicationScore;
  final double domainScore;
  final double confidenceScore;
  final double overallScore;
  final bool passed;
  final String feedback;
  final String engineLabel;
  final DateTime completedAt;
  final List<String> strengths;
  final List<String> improvements;
  final List<QuestionEvaluationItem> questionEvaluations;
}

class GroomingSubmission {
  const GroomingSubmission({
    this.fileName,
    this.s3Key,
    this.status = ReviewStatus.notSubmitted,
    this.score,
    this.reviewerRemarks,
    this.submittedAt,
  });

  final String? fileName;
  final String? s3Key;
  final ReviewStatus status;
  final double? score;
  final String? reviewerRemarks;
  final DateTime? submittedAt;
}

class NismSubmission {
  const NismSubmission({
    this.screenshotFileName,
    this.s3Key,
    this.certificateNumber,
    this.claimedScore,
    this.verifiedScore,
    this.status = ReviewStatus.notSubmitted,
    this.reviewerRemarks,
    this.submittedAt,
  });

  final String? screenshotFileName;
  final String? s3Key;
  final String? certificateNumber;
  final double? claimedScore;
  final double? verifiedScore;
  final ReviewStatus status;
  final String? reviewerRemarks;
  final DateTime? submittedAt;
}

class CertificateData {
  const CertificateData({
    required this.certificateCode,
    required this.candidateName,
    required this.bankName,
    required this.overallScore,
    required this.issuedAt,
    required this.verifyUrl,
  });

  final String certificateCode;
  final String candidateName;
  final String bankName;
  final double overallScore;
  final DateTime issuedAt;
  final String verifyUrl;
}
