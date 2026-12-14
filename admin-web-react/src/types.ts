export type TrainingStage =
  | 'BANK_PREP'
  | 'ASSESSMENT'
  | 'SELF_INTRO'
  | 'MOCK_INTERVIEW'
  | 'GROOMING'
  | 'NISM'
  | 'COMPLETED';

export type ReadinessStatus = 'IN_PROGRESS' | 'INTERVIEW_READY';
export type ReviewStatus = 'PENDING' | 'APPROVED' | 'REJECTED';

export interface Bank {
  id: string;
  name: string;
  code: string;
  roleTitle: string;
  description: string;
  assessmentQuestionCount?: number;
  assessmentTimerMinutes?: number;
}

export interface AssessmentQuestionItem {
  id: string;
  questionText: string;
  optionA: string;
  optionB: string;
  optionC?: string;
  optionD?: string;
  correctIndex: number;
  sequenceOrder: number;
}

export interface CandidateRecord {
  id: string;
  loginId: string;
  fullName: string;
  email: string;
  phone: string;
  bankId: string;
  bankName: string;
  currentStage: TrainingStage;
  readinessStatus: ReadinessStatus;
  assessmentScore?: number;
  mockScore?: number;
  groomingScore?: number;
  nismScore?: number;
  overallScore?: number;
  certificateCode?: string;
  bankPrepCompleted?: boolean;
  completedModuleIds?: string[];
  selfIntroScript?: string;
}

export interface GroomingReviewItem {
  id: string;
  candidateId: string;
  candidateName: string;
  loginId: string;
  bankName: string;
  videoS3Key: string;
  status: ReviewStatus;
  score?: number;
  remarks?: string;
  submittedAt: string;
}

export interface NismReviewItem {
  id: string;
  candidateId: string;
  candidateName: string;
  loginId: string;
  bankName: string;
  screenshotS3Key: string;
  certificateNo: string;
  claimedScore: number;
  verifiedScore?: number;
  status: ReviewStatus;
  remarks?: string;
  submittedAt: string;
}
