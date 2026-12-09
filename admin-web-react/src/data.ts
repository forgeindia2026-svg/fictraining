import {
  Bank,
  CandidateRecord,
  GroomingReviewItem,
  NismReviewItem,
} from './types';

export const API_BASE_URL =
  import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:8081/api/v1';

export async function loginAdminApi(loginId: string, password: string) {
  const payload = JSON.stringify({
    loginId: loginId.trim().toUpperCase(),
    password: password.trim(),
  });

  // Auto-wake retry loop (up to ~120s) for Render Free-Tier Spring Boot cold start
  const maxAttempts = 12;
  let lastStatus: number | null = null;

  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      const controller = new AbortController();
      const timer = window.setTimeout(() => controller.abort(), 25000);
      const res = await fetch(`${API_BASE_URL}/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: payload,
        signal: controller.signal,
      });
      window.clearTimeout(timer);

      if (res.status === 401 || res.status === 403) {
        throw new Error('Invalid Admin Login ID or Password.');
      }
      if (res.status === 502 || res.status === 503 || res.status === 504) {
        lastStatus = res.status;
        if (attempt < maxAttempts) {
          await new Promise((r) => setTimeout(r, 4000));
          continue;
        }
      }
      if (!res.ok) {
        throw new Error(
          `Server returned status ${res.status}. Please retry in a moment.`
        );
      }
      return (await res.json()) as {
        accessToken: string;
        loginId: string;
        fullName: string;
        role: string;
      };
    } catch (err) {
      if (
        err instanceof Error &&
        err.message.includes('Invalid Admin Login ID')
      ) {
        throw err;
      }
      if (attempt < maxAttempts) {
        await new Promise((r) => setTimeout(r, 4000));
        continue;
      }
    }
  }

  throw new Error(
    `Cloud server took longer than expected to wake up${lastStatus ? ` (${lastStatus})` : ''}. Please click Sign In once more.`
  );
}

export const INITIAL_BANKS: Bank[] = [
  {
    id: 'bank-hdfc',
    name: 'HDFC Bank',
    code: 'HDFC',
    roleTitle: 'Retail Banking & Relationship Officer Track',
    description: 'Day 1-2 HDFC product prep, assessment, grooming & NISM V-A readiness.',
  },
  {
    id: 'bank-icici',
    name: 'ICICI Bank',
    code: 'ICICI',
    roleTitle: 'Deputy Manager — Branch Banking Track',
    description: 'Retail operations, KYC/AML compliance, customer advisory & NISM.',
  },
  {
    id: 'bank-axis',
    name: 'Axis Bank',
    code: 'AXIS',
    roleTitle: 'Assistant Manager — Retail Assets Track',
    description: 'CASA acquisition, retail loans, wealth cross-sell & NISM readiness.',
  },
];

export const INITIAL_CANDIDATES: CandidateRecord[] = [
  {
    id: 'cand-1',
    loginId: 'FIC-HDFC-2026-01',
    fullName: 'Arun Kumar S',
    email: 'arun.kumar@fictraining.in',
    phone: '+91 98401 22450',
    bankId: 'bank-hdfc',
    bankName: 'HDFC Bank',
    currentStage: 'NISM',
    readinessStatus: 'IN_PROGRESS',
    assessmentScore: 88,
    mockScore: 84,
    groomingScore: 90,
  },
  {
    id: 'cand-2',
    loginId: 'FIC-HDFC-2026-02',
    fullName: 'Priya Dharshini M',
    email: 'priya.m@fictraining.in',
    phone: '+91 97890 11234',
    bankId: 'bank-hdfc',
    bankName: 'HDFC Bank',
    currentStage: 'GROOMING',
    readinessStatus: 'IN_PROGRESS',
    assessmentScore: 80,
    mockScore: 82,
  },
  {
    id: 'cand-3',
    loginId: 'FIC-ICICI-2026-01',
    fullName: 'Karthik Rajendran',
    email: 'karthik.r@fictraining.in',
    phone: '+91 90031 88421',
    bankId: 'bank-icici',
    bankName: 'ICICI Bank',
    currentStage: 'COMPLETED',
    readinessStatus: 'INTERVIEW_READY',
    assessmentScore: 92,
    mockScore: 86,
    groomingScore: 90,
    nismScore: 84,
    overallScore: 87.8,
    certificateCode: 'FIC-ICICI-2026-9941A2',
  },
];

export const INITIAL_GROOMING_QUEUE: GroomingReviewItem[] = [
  {
    id: 'grm-1',
    candidateId: 'cand-2',
    candidateName: 'Priya Dharshini M',
    loginId: 'FIC-HDFC-2026-02',
    bankName: 'HDFC Bank',
    videoS3Key: 'candidates/FIC-HDFC-2026-02/grooming/formal_dresscode_intro.mp4',
    status: 'PENDING',
    submittedAt: 'Today, 11:20 AM',
  },
];

export const INITIAL_NISM_QUEUE: NismReviewItem[] = [
  {
    id: 'nism-1',
    candidateId: 'cand-1',
    candidateName: 'Arun Kumar S',
    loginId: 'FIC-HDFC-2026-01',
    bankName: 'HDFC Bank',
    screenshotS3Key: 'candidates/FIC-HDFC-2026-01/nism/nism_va_scorecard.png',
    certificateNo: 'NISM-VA-2026-8812',
    claimedScore: 84,
    status: 'PENDING',
    submittedAt: 'Today, 01:45 PM',
  },
];
