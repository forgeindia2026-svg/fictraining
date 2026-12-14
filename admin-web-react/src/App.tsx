import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Award,
  BookOpen,
  Building2,
  CheckCircle2,
  ClipboardList,
  ExternalLink,
  Eye,
  EyeOff,
  FileCheck2,
  FileText,
  Image,
  KeyRound,
  LayoutDashboard,
  Loader2,
  LogOut,
  Mic,
  MoreVertical,
  Pencil,
  Plus,
  Search,
  ShieldCheck,
  Smartphone,
  Trash2,
  UploadCloud,
  UserCheck,
  Users,
  Video,
  X,
  XCircle,
} from 'lucide-react';
import {
  API_BASE_URL,
  INITIAL_BANKS,
  INITIAL_CANDIDATES,
  INITIAL_GROOMING_QUEUE,
  INITIAL_NISM_QUEUE,
  loginAdminApi,
} from './data';
import {
  Bank,
  CandidateRecord,
  GroomingReviewItem,
  NismReviewItem,
} from './types';
import { AssessmentBankPanel } from './components/AssessmentBankPanel';

type NavTab =
  | 'dashboard'
  | 'candidates'
  | 'banks'
  | 'content'
  | 'assessment'
  | 'mock_videos'
  | 'grooming'
  | 'nism';

interface MockInterviewRecord {
  id: string;
  candidateName: string;
  loginId: string;
  bankName: string;
  evaluationMode: string;
  communicationScore: number;
  domainScore: number;
  confidenceScore: number;
  overallScore: number;
  passed: boolean;
  feedback?: string;
  recordingUrl?: string;
  completedAt: string;
}

function toSnapshotSrc(raw: string): string {
  if (!raw) return '';
  if (raw.startsWith('data:image/')) return raw;
  if (raw.startsWith('iVBOR')) return `data:image/png;base64,${raw}`;
  return `data:image/jpeg;base64,${raw}`;
}

function extractAutoVideoThumbnail(videoFile: File): Promise<File | null> {
  return new Promise((resolve) => {
    const objectUrl = URL.createObjectURL(videoFile);
    const video = document.createElement('video');
    video.preload = 'metadata';
    video.muted = true;
    video.playsInline = true;
    let settled = false;

    const finish = (file: File | null) => {
      if (settled) return;
      settled = true;
      URL.revokeObjectURL(objectUrl);
      video.removeAttribute('src');
      video.load();
      resolve(file);
    };

    const timeout = window.setTimeout(() => finish(null), 6000);

    video.onloadedmetadata = () => {
      const targetTime =
        Number.isFinite(video.duration) && video.duration > 0.5
          ? Math.min(1.5, video.duration * 0.25)
          : 0.2;
      video.currentTime = targetTime;
    };

    video.onseeked = () => {
      try {
        const w = 640;
        const h =
          video.videoWidth > 0 && video.videoHeight > 0
            ? Math.round((w * video.videoHeight) / video.videoWidth)
            : 360;
        const canvas = document.createElement('canvas');
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          window.clearTimeout(timeout);
          finish(null);
          return;
        }
        ctx.drawImage(video, 0, 0, w, h);
        canvas.toBlob(
          (blob) => {
            window.clearTimeout(timeout);
            if (!blob) {
              finish(null);
              return;
            }
            finish(new File([blob], 'auto_video_thumb.jpg', { type: 'image/jpeg' }));
          },
          'image/jpeg',
          0.86
        );
      } catch {
        window.clearTimeout(timeout);
        finish(null);
      }
    };

    video.onerror = () => {
      window.clearTimeout(timeout);
      finish(null);
    };

    video.src = objectUrl;
  });
}

interface MockQuestionItem {
  id: string;
  bankId: string;
  bankName: string;
  category: string;
  questionText: string;
  sampleAnswer?: string;
  sequenceOrder: number;
}

interface LiveInterviewSession {
  loginId: string;
  candidateName: string;
  bankName: string;
  currentTurn: number;
  maxTurns: number;
  currentQuestion: string;
  phase: string;
  elapsedSeconds: number;
  recordingVideo: boolean;
  snapshotBase64?: string;
  updatedAt: string;
}

interface DemoQuestionDraft {
  question: string;
  optionA: string;
  optionB: string;
  optionC: string;
  optionD: string;
  correctIndex: number;
}

const EMPTY_DEMO_QUESTION: DemoQuestionDraft = {
  question: '',
  optionA: '',
  optionB: '',
  optionC: '',
  optionD: '',
  correctIndex: 0,
};

function parseDemoQuestionsFromServer(m: {
  demoQuestionsJson?: string;
  demoQuestion?: string;
  demoOptionA?: string;
  demoOptionB?: string;
  demoOptionC?: string;
  demoOptionD?: string;
  demoCorrectIndex?: number;
}): DemoQuestionDraft[] {
  if (m.demoQuestionsJson && m.demoQuestionsJson.trim()) {
    try {
      const arr = JSON.parse(m.demoQuestionsJson) as Array<Partial<DemoQuestionDraft>>;
      if (Array.isArray(arr) && arr.length > 0) {
        const cleaned = arr
          .filter((q) => q && typeof q.question === 'string' && q.question.trim().length > 0)
          .map((q) => ({
            question: (q.question ?? '').trim(),
            optionA: (q.optionA ?? '').trim(),
            optionB: (q.optionB ?? '').trim(),
            optionC: (q.optionC ?? '').trim(),
            optionD: (q.optionD ?? '').trim(),
            correctIndex: typeof q.correctIndex === 'number' ? q.correctIndex : 0,
          }));
        if (cleaned.length > 0) return cleaned;
      }
    } catch {
      // Fallback to single legacy fields
    }
  }
  if (m.demoQuestion && m.demoQuestion.trim()) {
    return [
      {
        question: m.demoQuestion.trim(),
        optionA: (m.demoOptionA ?? '').trim(),
        optionB: (m.demoOptionB ?? '').trim(),
        optionC: (m.demoOptionC ?? '').trim(),
        optionD: (m.demoOptionD ?? '').trim(),
        correctIndex: m.demoCorrectIndex ?? 0,
      },
    ];
  }
  return [];
}

interface TrainingContentItem {
  id: string;
  bankName: string;
  dayNumber: number;
  dayTitle?: string;
  category: 'BANK_PREP' | 'SELF_INTRO_GUIDE' | 'GROOMING_GUIDE' | 'NISM_MATERIAL';
  contentType: 'VIDEO' | 'PDF';
  title: string;
  mediaUrl: string;
  pdfUrl?: string;
  thumbnailUrl?: string;
  demoQuestion?: string;
  demoOptionA?: string;
  demoOptionB?: string;
  demoOptionC?: string;
  demoOptionD?: string;
  demoCorrectIndex?: number;
  demoQuestions?: DemoQuestionDraft[];
}

function formatCandidateMobileLogin(loginId?: string, phone?: string): string {
  const cleanLogin = (loginId ?? '').trim();
  if (/^\d{10}$/.test(cleanLogin)) return cleanLogin;
  const rawPhone = (phone ?? '').trim();
  let digits = rawPhone.replace(/\D/g, '');
  if (digits.length === 12 && digits.startsWith('91')) digits = digits.slice(2);
  if (digits.length === 11 && digits.startsWith('0')) digits = digits.slice(1);
  if (digits.length === 10 && digits !== '9000000000') return digits;
  return cleanLogin || rawPhone || '—';
}

function computeCandidateCompletion(
  c: CandidateRecord,
  allContent: TrainingContentItem[]
): {
  percent: number;
  doneLessons: number;
  totalLessons: number;
  completedStages: number;
  stageLabel: string;
} {
  const bankLessons = allContent.filter(
    (m) => m.category === 'BANK_PREP' && m.bankName === c.bankName
  );
  const totalLessons = bankLessons.length;
  const doneSet = new Set(c.completedModuleIds ?? []);
  const stageOrder: Record<CandidateRecord['currentStage'], number> = {
    BANK_PREP: 0,
    ASSESSMENT: 1,
    SELF_INTRO: 2,
    MOCK_INTERVIEW: 3,
    GROOMING: 4,
    NISM: 5,
    COMPLETED: 7,
  };
  const stageLabels: Record<CandidateRecord['currentStage'], string> = {
    BANK_PREP: 'Stage 1/7 • Lessons',
    ASSESSMENT: 'Stage 2/7 • Assessment',
    SELF_INTRO: 'Stage 3/7 • Self Intro',
    MOCK_INTERVIEW: 'Stage 4/7 • AI Interview',
    GROOMING: 'Stage 5/7 • Grooming',
    NISM: 'Stage 6/7 • NISM Check',
    COMPLETED: '7/7 • Completed',
  };
  const stageIdx = stageOrder[c.currentStage] ?? 0;
  const prepFinished = Boolean(c.bankPrepCompleted) || stageIdx >= 1;
  const doneLessons = prepFinished
    ? totalLessons
    : bankLessons.filter((m) => doneSet.has(m.id)).length;

  const lessonFraction =
    prepFinished
      ? 1
      : totalLessons > 0
      ? Math.min(1, doneLessons / totalLessons)
      : 0;

  let pct = 0;
  if (c.readinessStatus === 'INTERVIEW_READY' || c.currentStage === 'COMPLETED') {
    pct = 100;
  } else if (stageIdx === 0) {
    // Stage 1 lessons account for the first 30% of overall journey so even 1 finished lesson shows real %!
    pct = Math.round(lessonFraction * 30);
  } else {
    // Stage 1 done = 30%, remaining 5 stages add 14% each -> 100%
    pct = Math.min(98, Math.round(30 + (stageIdx - 1) * 14));
  }

  return {
    percent: pct,
    doneLessons,
    totalLessons,
    completedStages: c.currentStage === 'COMPLETED' ? 7 : stageIdx,
    stageLabel: stageLabels[c.currentStage] ?? c.currentStage,
  };
}

interface CandidateDetailedProgressModalData {
  candidate: CandidateRecord;
  bankLessons: Array<{
    id: string;
    dayNumber: number;
    dayTitle?: string;
    title: string;
    contentType: string;
  }>;
  assessmentAttempts: Array<{
    attemptNumber: number;
    correctAnswers: number;
    totalQuestions: number;
    scorePercent: number;
    passed: boolean;
    submittedAt?: string;
  }>;
  mockInterviews: Array<{
    overallScore: number;
    communicationScore: number;
    domainScore: number;
    confidenceScore: number;
    passed: boolean;
    recordingUrl?: string;
    completedAt?: string;
  }>;
  groomingSubmissions: Array<{
    reviewStatus: string;
    score?: number;
  }>;
  nismSubmissions: Array<{
    verificationStatus: string;
    claimedScore?: number;
    verifiedScore?: number;
    certificateNo?: string;
  }>;
  certificateCode?: string;
}

const INITIAL_CONTENT: TrainingContentItem[] = [
  {
    id: 'mod-1',
    bankName: 'HDFC Bank',
    dayNumber: 1,
    category: 'BANK_PREP',
    contentType: 'VIDEO',
    title: 'HDFC Bank Overview & Retail Banking Products',
    mediaUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
  },
  {
    id: 'mod-2',
    bankName: 'HDFC Bank',
    dayNumber: 1,
    category: 'BANK_PREP',
    contentType: 'VIDEO',
    title: 'KYC, AML & RBI Compliance Essentials',
    mediaUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
  },
  {
    id: 'mod-3',
    bankName: 'HDFC Bank',
    dayNumber: 2,
    category: 'BANK_PREP',
    contentType: 'PDF',
    title: 'Asset Products & Branch Operations Study Guide',
    mediaUrl: 's3://fic-banking-training-media/banks/hdfc/day2_guide.pdf',
  },
];

export default function App() {
  const [adminUser, setAdminUser] = useState<{
    loginId: string;
    fullName: string;
    mode: 'DEMO' | 'LIVE';
    token?: string;
  } | null>(() => {
    try {
      const saved = localStorage.getItem('fic_admin_session');
      return saved ? JSON.parse(saved) : null;
    } catch {
      return null;
    }
  });

  const [loginId, setLoginId] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isLoggingIn, setIsLoggingIn] = useState(false);
  const [serverOnline, setServerOnline] = useState<boolean | null>(null);
  const [loginError, setLoginError] = useState<string | null>(null);

  const [activeTab, setActiveTab] = useState<NavTab>('dashboard');
  const [banks, setBanks] = useState<Bank[]>(INITIAL_BANKS);
  const [candidates, setCandidates] =
    useState<CandidateRecord[]>(INITIAL_CANDIDATES);
  const [groomingQueue, setGroomingQueue] = useState<GroomingReviewItem[]>(
    INITIAL_GROOMING_QUEUE
  );
  const [nismQueue, setNismQueue] =
    useState<NismReviewItem[]>(INITIAL_NISM_QUEUE);
  const [mockRecordings, setMockRecordings] = useState<MockInterviewRecord[]>(
    []
  );
  const [liveSessions, setLiveSessions] = useState<LiveInterviewSession[]>([]);
  const prevLiveCountRef = useRef(0);
  const [watchingLoginId, setWatchingLoginId] = useState<string | null>(null);
  const [watchStatus, setWatchStatus] = useState<string>('');
  const liveVideoRef = useRef<HTMLVideoElement | null>(null);
  const liveStreamRef = useRef<MediaStream | null>(null);
  const peerConnRef = useRef<RTCPeerConnection | null>(null);
  const watchPollRef = useRef<number | null>(null);

  function attachLiveVideoEl(el: HTMLVideoElement | null) {
    liveVideoRef.current = el;
    if (el && liveStreamRef.current && el.srcObject !== liveStreamRef.current) {
      el.srcObject = liveStreamRef.current;
      void el.play().catch(() => {});
    }
  }
  const [mockQuestions, setMockQuestions] = useState<MockQuestionItem[]>([]);
  const [mqBankId, setMqBankId] = useState(INITIAL_BANKS[0].id);
  const [mqCategory, setMqCategory] = useState('Self Introduction');
  const [mqText, setMqText] = useState('');
  const [mqAnswer, setMqAnswer] = useState('');
  const [mqStatus, setMqStatus] = useState<string | null>(null);
  const [mockSubTab, setMockSubTab] = useState<'live' | 'questions'>('live');
  const [mqBankFilter, setMqBankFilter] = useState('ALL');
  const [mqSearch, setMqSearch] = useState('');
  const [candSearch, setCandSearch] = useState('');
  const [progressModal, setProgressModal] =
    useState<CandidateDetailedProgressModalData | null>(null);
  const [loadingProgressId, setLoadingProgressId] = useState<string | null>(
    null
  );
  const [openCandidateMenuId, setOpenCandidateMenuId] = useState<string | null>(
    null
  );
  const [showUploadModal, setShowUploadModal] = useState(false);
  const [contentSearch, setContentSearch] = useState('');
  const [contentBankFilter, setContentBankFilter] = useState('ALL');
  const [contentCatFilter, setContentCatFilter] = useState('ALL');
  const [openContentMenuId, setOpenContentMenuId] = useState<string | null>(
    null
  );

  // Onboarding Form State
  const [newBankId, setNewBankId] = useState(INITIAL_BANKS[0].id);
  const [newName, setNewName] = useState('');
  const [newEmail, setNewEmail] = useState('');
  const [newPhone, setNewPhone] = useState('');
  const [newCustomPassword, setNewCustomPassword] = useState('');
  const [isOnboarding, setIsOnboarding] = useState(false);
  const [generatedCreds, setGeneratedCreds] = useState<string | null>(null);

  // Add Bank Form State
  const [bankName, setBankName] = useState('');
  const [bankCode, setBankCode] = useState('');
  const [bankRole, setBankRole] = useState('');

  // Training Videos & PDFs State
  const [contentItems, setContentItems] =
    useState<TrainingContentItem[]>(INITIAL_CONTENT);
  const [modBankId, setModBankId] = useState(INITIAL_BANKS[0].id);
  const [modCategory, setModCategory] = useState<
    'BANK_PREP' | 'SELF_INTRO_GUIDE' | 'GROOMING_GUIDE' | 'NISM_MATERIAL'
  >('BANK_PREP');
  const [modDay, setModDay] = useState('1');
  const [modDayTitle, setModDayTitle] = useState('');
  const [modType, setModType] = useState<'VIDEO' | 'PDF'>('VIDEO');
  const [modTitle, setModTitle] = useState('');
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [selectedPdfFile, setSelectedPdfFile] = useState<File | null>(null);
  const [customThumbFile, setCustomThumbFile] = useState<File | null>(null);
  const [autoThumbFile, setAutoThumbFile] = useState<File | null>(null);
  const [thumbPreviewUrl, setThumbPreviewUrl] = useState<string | null>(null);
  const [uploadStatus, setUploadStatus] = useState<string | null>(null);
  const [isUploadingFile, setIsUploadingFile] = useState(false);

  // Lesson Demo Questions (Unlimited Quick Knowledge Check Questions per Lesson)
  const [modDemoQuestions, setModDemoQuestions] = useState<DemoQuestionDraft[]>([
    { ...EMPTY_DEMO_QUESTION },
  ]);

  // Edit Existing Lesson Demo Questions State
  const [editingDemoId, setEditingDemoId] = useState<string | null>(null);
  const [editDemoQuestions, setEditDemoQuestions] = useState<DemoQuestionDraft[]>([
    { ...EMPTY_DEMO_QUESTION },
  ]);
  const [savingDemoQ, setSavingDemoQ] = useState(false);

  // Edit Existing Lesson Details & Media State
  const [editingModuleId, setEditingModuleId] = useState<string | null>(null);
  const [editModCategory, setEditModCategory] = useState<
    'BANK_PREP' | 'SELF_INTRO_GUIDE' | 'GROOMING_GUIDE' | 'NISM_MATERIAL'
  >('BANK_PREP');
  const [editModDay, setEditModDay] = useState('1');
  const [editModDayTitle, setEditModDayTitle] = useState('');
  const [editModTitle, setEditModTitle] = useState('');
  const [editVideoFile, setEditVideoFile] = useState<File | null>(null);
  const [editPdfFile, setEditPdfFile] = useState<File | null>(null);
  const [savingEditModule, setSavingEditModule] = useState(false);

  // Review Score Inputs
  const [groomingScores, setGroomingScores] = useState<Record<string, string>>({
    'grm-1': '88',
  });
  const [nismScores, setNismScores] = useState<Record<string, string>>({
    'nism-1': '84',
  });

  const pendingGroomingCount = useMemo(
    () => groomingQueue.filter((g) => g.status === 'PENDING').length,
    [groomingQueue]
  );
  const pendingNismCount = useMemo(
    () => nismQueue.filter((n) => n.status === 'PENDING').length,
    [nismQueue]
  );
  const interviewReadyCount = useMemo(
    () =>
      candidates.filter((c) => c.readinessStatus === 'INTERVIEW_READY').length,
    [candidates]
  );

  useEffect(() => {
    if (adminUser?.mode !== 'LIVE' || !adminUser.token) {
      return;
    }
    const token = adminUser.token;
    let cancelled = false;

    async function pollLive() {
      try {
        const res = await fetch(`${API_BASE_URL}/admin/mock-interviews/live`, {
          headers: { Authorization: `Bearer ${token}` },
        });
        if (!res.ok || cancelled) return;
        const sessions = (await res.json()) as LiveInterviewSession[];
        if (cancelled) return;
        setLiveSessions(sessions);
        if (prevLiveCountRef.current > 0 && sessions.length < prevLiveCountRef.current) {
          void loadLiveBanksAndModules(token);
        }
        prevLiveCountRef.current = sessions.length;
      } catch {
        // Ignore transient poll errors
      }
    }

    void pollLive();
    const timer = window.setInterval(pollLive, 3000);
    return () => {
      cancelled = true;
      window.clearInterval(timer);
    };
  }, [adminUser]);

  function stopWatchingLive() {
    if (watchPollRef.current != null) {
      window.clearInterval(watchPollRef.current);
      watchPollRef.current = null;
    }
    if (peerConnRef.current) {
      try {
        peerConnRef.current.close();
      } catch {
        // ignore
      }
      peerConnRef.current = null;
    }
    liveStreamRef.current = null;
    if (liveVideoRef.current) {
      liveVideoRef.current.srcObject = null;
    }
    setWatchingLoginId(null);
    setWatchStatus('');
  }

  async function startWatchingLive(targetLoginId: string) {
    if (adminUser?.mode !== 'LIVE' || !adminUser.token) return;
    stopWatchingLive();

    const token = adminUser.token;
    const watchSessionId = `watch-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    setWatchingLoginId(targetLoginId);
    setWatchStatus('Connecting to live WebRTC video + audio stream...');

    try {
      const pc = new RTCPeerConnection({
        iceServers: [
          { urls: 'stun:stun.l.google.com:19302' },
          { urls: 'stun:stun1.l.google.com:19302' },
          { urls: 'stun:stun2.l.google.com:19302' },
          { urls: 'stun:stun3.l.google.com:19302' },
          { urls: 'stun:stun.cloudflare.com:3478' },
        ],
      });
      peerConnRef.current = pc;

      pc.addTransceiver('video', { direction: 'recvonly' });
      pc.addTransceiver('audio', { direction: 'recvonly' });

      const remoteStream = new MediaStream();
      liveStreamRef.current = remoteStream;
      pc.ontrack = (event) => {
        if (event.streams && event.streams[0]) {
          event.streams[0].getTracks().forEach((t) => remoteStream.addTrack(t));
        } else if (event.track) {
          remoteStream.addTrack(event.track);
        }
        if (liveVideoRef.current) {
          liveVideoRef.current.srcObject = remoteStream;
          void liveVideoRef.current.play().catch(() => {});
        }
        setWatchStatus('LIVE VIDEO + AUDIO STREAMING');
      };

      pc.onconnectionstatechange = () => {
        if (pc.connectionState === 'connected') {
          setWatchStatus('LIVE VIDEO + AUDIO CONNECTED');
        } else if (
          pc.connectionState === 'failed' ||
          pc.connectionState === 'disconnected'
        ) {
          setWatchStatus(`Connection ${pc.connectionState} — click Retry to reconnect`);
        }
      };

      pc.onicecandidate = (event) => {
        if (!event.candidate) return;
        void fetch(
          `${API_BASE_URL}/admin/mock-interviews/live/${encodeURIComponent(targetLoginId)}/ice`,
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({
              watchSessionId,
              candidate: {
                candidate: event.candidate.candidate,
                sdpMid: event.candidate.sdpMid,
                sdpMLineIndex: event.candidate.sdpMLineIndex,
              },
            }),
          }
        );
      };

      const offer = await pc.createOffer();
      await pc.setLocalDescription(offer);

      await fetch(
        `${API_BASE_URL}/admin/mock-interviews/live/${encodeURIComponent(targetLoginId)}/offer`,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`,
          },
          body: JSON.stringify({
            watchSessionId,
            sdp: offer.sdp,
            type: offer.type,
            iceCandidates: [],
          }),
        }
      );

      let remoteDescSet = false;
      let addedCandIce = 0;

      watchPollRef.current = window.setInterval(async () => {
        try {
          const res = await fetch(
            `${API_BASE_URL}/admin/mock-interviews/live/${encodeURIComponent(
              targetLoginId
            )}/signal?watchSessionId=${encodeURIComponent(watchSessionId)}`,
            { headers: { Authorization: `Bearer ${token}` } }
          );
          if (!res.ok) return;
          const sig = (await res.json()) as {
            answerSdp?: string;
            answerType?: RTCSdpType;
            candidateIceCandidates?: RTCIceCandidateInit[];
          };
          if (!remoteDescSet && sig.answerSdp) {
            await pc.setRemoteDescription({
              type: sig.answerType ?? 'answer',
              sdp: sig.answerSdp,
            });
            remoteDescSet = true;
            setWatchStatus('Handshake complete — loading live video...');
          }
          const cands = sig.candidateIceCandidates ?? [];
          if (remoteDescSet && cands.length > addedCandIce) {
            for (let i = addedCandIce; i < cands.length; i++) {
              try {
                await pc.addIceCandidate(cands[i]);
              } catch {
                // ignore duplicate/late candidate
              }
            }
            addedCandIce = cands.length;
          }
        } catch {
          // ignore transient poll error
        }
      }, 1500);
    } catch (err) {
      setWatchStatus(
        `Unable to start live stream: ${err instanceof Error ? err.message : 'WebRTC error'}`
      );
    }
  }

  async function handleLogin(useLiveBackend: boolean) {
    setLoginError(null);
    if (useLiveBackend) {
      if (!loginId.trim() || !password.trim()) {
        setLoginError('Please enter your Admin Login ID and Password.');
        return;
      }
      setIsLoggingIn(true);
      try {
        const res = await loginAdminApi(loginId, password);
        const session = {
          loginId: res.loginId,
          fullName: res.fullName,
          mode: 'LIVE' as const,
          token: res.accessToken,
        };
        localStorage.setItem('fic_admin_session', JSON.stringify(session));
        setAdminUser(session);
        void loadLiveBanksAndModules(res.accessToken);
      } catch (err) {
        setLoginError(
          err instanceof Error ? err.message : 'Unable to connect to cloud server.'
        );
      } finally {
        setIsLoggingIn(false);
      }
      return;
    }
    const demoSession = {
      loginId: (loginId.trim() || 'ADMIN-FIC-01').toUpperCase(),
      fullName: 'FIC Operations Admin',
      mode: 'DEMO' as const,
    };
    localStorage.setItem('fic_admin_session', JSON.stringify(demoSession));
    setAdminUser(demoSession);
  }

  useEffect(() => {
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      void loadLiveBanksAndModules(adminUser.token);
      return;
    }
    if (adminUser) return;

    let active = true;
    const pingServer = async () => {
      try {
        const res = await fetch(`${API_BASE_URL}/public/media/health`);
        if (active && res.ok) {
          setServerOnline(true);
          return true;
        }
      } catch {
        // still waking
      }
      if (active) setServerOnline(false);
      return false;
    };

    void pingServer();
    const timer = window.setInterval(async () => {
      const ok = await pingServer();
      if (ok) window.clearInterval(timer);
    }, 6000);

    return () => {
      active = false;
      window.clearInterval(timer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [adminUser?.loginId, adminUser?.mode]);

  async function handleOnboardCandidate(e: React.FormEvent) {
    e.preventDefault();
    if (!newName.trim() || isOnboarding) return;

    // Extract normalized 10-digit mobile number to use directly as Candidate Login ID
    let phoneDigits = newPhone.replace(/\D/g, '');
    if (phoneDigits.length === 12 && phoneDigits.startsWith('91')) {
      phoneDigits = phoneDigits.slice(2);
    } else if (phoneDigits.length === 11 && phoneDigits.startsWith('0')) {
      phoneDigits = phoneDigits.slice(1);
    }
    if (phoneDigits.length < 10) {
      setGeneratedCreds(
        'Please enter a valid 10-digit Mobile Number — candidates sign in using their Phone Number.'
      );
      return;
    }

    const bank = banks.find((b) => b.id === newBankId) ?? banks[0];
    const createdLoginId = phoneDigits;
    const tempPassword =
      newCustomPassword.trim() ||
      `${bank.code.toLowerCase()}@${Math.floor(100 + Math.random() * 900)}`;

    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      setIsOnboarding(true);
      setGeneratedCreds('Creating candidate in live database...');
      try {
        const res = await fetch(`${API_BASE_URL}/admin/candidates`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${adminUser.token}`,
          },
          body: JSON.stringify({
            loginId: createdLoginId,
            password: tempPassword,
            fullName: newName.trim(),
            email: newEmail.trim() || `${createdLoginId}@fictraining.in`,
            phone: phoneDigits,
            bankId: bank.id,
          }),
        });
        if (!res.ok) {
          const errText = await res.text();
          setGeneratedCreds(`Failed to onboard candidate: ${errText || res.status}`);
          return;
        }
        const saved = (await res.json()) as { id?: string };
        setCandidates((prev) => [
          {
            id: saved.id ?? `cand-${Date.now()}`,
            loginId: createdLoginId,
            fullName: newName.trim(),
            email: newEmail.trim() || `${createdLoginId}@fictraining.in`,
            phone: phoneDigits,
            bankId: bank.id,
            bankName: bank.name,
            currentStage: 'BANK_PREP',
            readinessStatus: 'IN_PROGRESS',
          },
          ...prev,
        ]);
        setGeneratedCreds(
          `Saved to Live DB: ${newName.trim()} (${bank.name}) — Login Phone No: ${createdLoginId} | Password: ${tempPassword}`
        );
        void loadLiveBanksAndModules(adminUser.token);
      } catch (err) {
        setGeneratedCreds(
          `Error onboarding candidate: ${err instanceof Error ? err.message : 'Network error'}`
        );
        return;
      } finally {
        setIsOnboarding(false);
      }
    } else {
      const created: CandidateRecord = {
        id: `cand-${Date.now()}`,
        loginId: createdLoginId,
        fullName: newName.trim(),
        email: newEmail.trim() || 'candidate@fictraining.in',
        phone: phoneDigits,
        bankId: bank.id,
        bankName: bank.name,
        currentStage: 'BANK_PREP',
        readinessStatus: 'IN_PROGRESS',
      };
      setCandidates((prev) => [created, ...prev]);
      setGeneratedCreds(
        `Created ${created.fullName} (${bank.name}) — Login Phone No: ${createdLoginId} | Password: ${tempPassword}`
      );
    }
    setNewName('');
    setNewEmail('');
    setNewPhone('');
    setNewCustomPassword('');
  }

  async function handleOpenCandidateProgress(cand: CandidateRecord) {
    setLoadingProgressId(cand.id);
    try {
      if (adminUser?.mode === 'LIVE' && adminUser.token) {
        const res = await fetch(
          `${API_BASE_URL}/admin/candidates/${encodeURIComponent(cand.id)}/progress`,
          {
            headers: { Authorization: `Bearer ${adminUser.token}` },
          }
        );
        if (res.ok) {
          const data = (await res.json()) as {
            profile?: {
              bankPrepCompleted?: boolean;
              completedModuleIds?: string;
              selfIntroScript?: string;
            };
            bankLessons?: CandidateDetailedProgressModalData['bankLessons'];
            assessmentAttempts?: CandidateDetailedProgressModalData['assessmentAttempts'];
            mockInterviews?: CandidateDetailedProgressModalData['mockInterviews'];
            groomingSubmissions?: CandidateDetailedProgressModalData['groomingSubmissions'];
            nismSubmissions?: CandidateDetailedProgressModalData['nismSubmissions'];
            certificate?: { certificateCode?: string } | null;
          };
          const updatedCand: CandidateRecord = {
            ...cand,
            bankPrepCompleted:
              data.profile?.bankPrepCompleted ?? cand.bankPrepCompleted,
            completedModuleIds: data.profile?.completedModuleIds
              ? data.profile.completedModuleIds
                  .split(',')
                  .map((s) => s.trim())
                  .filter(Boolean)
              : cand.completedModuleIds ?? [],
            selfIntroScript:
              data.profile?.selfIntroScript ?? cand.selfIntroScript,
            certificateCode:
              data.certificate?.certificateCode ?? cand.certificateCode,
          };
          setProgressModal({
            candidate: updatedCand,
            bankLessons: data.bankLessons ?? [],
            assessmentAttempts: data.assessmentAttempts ?? [],
            mockInterviews: data.mockInterviews ?? [],
            groomingSubmissions: data.groomingSubmissions ?? [],
            nismSubmissions: data.nismSubmissions ?? [],
            certificateCode: data.certificate?.certificateCode,
          });
          return;
        }
      }
      // Fallback using loaded Admin state
      const fallbackLessons = contentItems
        .filter(
          (m) => m.category === 'BANK_PREP' && m.bankName === cand.bankName
        )
        .map((m) => ({
          id: m.id,
          dayNumber: m.dayNumber,
          dayTitle: m.dayTitle,
          title: m.title,
          contentType: m.contentType,
        }));
      setProgressModal({
        candidate: cand,
        bankLessons: fallbackLessons,
        assessmentAttempts: [],
        mockInterviews: [],
        groomingSubmissions: [],
        nismSubmissions: [],
        certificateCode: cand.certificateCode,
      });
    } finally {
      setLoadingProgressId(null);
    }
  }

  async function handleUpdateCandidatePhone(cand: CandidateRecord) {
    const raw = window.prompt(
      `Enter 10-digit Mobile Number for ${cand.fullName} (this becomes their Login ID):`,
      cand.phone && cand.phone.replace(/\D/g, '').length >= 10
        ? cand.phone.replace(/\D/g, '').slice(-10)
        : ''
    );
    if (!raw) return;
    let digits = raw.replace(/\D/g, '');
    if (digits.length === 12 && digits.startsWith('91')) digits = digits.slice(2);
    if (digits.length === 11 && digits.startsWith('0')) digits = digits.slice(1);
    if (digits.length < 10) {
      setGeneratedCreds('Please enter a valid 10-digit Mobile Number.');
      return;
    }

    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const res = await fetch(
          `${API_BASE_URL}/admin/candidates/${encodeURIComponent(cand.loginId)}/phone`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify({ phone: digits }),
          }
        );
        if (!res.ok) {
          const msg = await res.text();
          throw new Error(msg || `Status ${res.status}`);
        }
        setCandidates((prev) =>
          prev.map((c) =>
            c.id === cand.id ? { ...c, loginId: digits, phone: digits } : c
          )
        );
        setGeneratedCreds(
          `Updated ${cand.fullName} -> Mobile Login ID is now ${digits}`
        );
      } catch (err) {
        setGeneratedCreds(
          `Failed to update mobile number: ${err instanceof Error ? err.message : 'Server error'}`
        );
      }
    } else {
      setCandidates((prev) =>
        prev.map((c) =>
          c.id === cand.id ? { ...c, loginId: digits, phone: digits } : c
        )
      );
      setGeneratedCreds(
        `Demo Mobile Login ID updated for ${cand.fullName} -> ${digits}`
      );
    }
  }

  async function handleResetCandidatePassword(loginIdToReset: string) {
    const nextPwd = window.prompt(
      `Enter a new password for ${loginIdToReset} (min 4 characters):`,
      '123123'
    );
    if (!nextPwd || nextPwd.trim().length < 4) return;
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const res = await fetch(
          `${API_BASE_URL}/admin/candidates/${encodeURIComponent(loginIdToReset)}/password`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify({ password: nextPwd.trim() }),
          }
        );
        if (!res.ok) {
          throw new Error(`Status ${res.status}`);
        }
        setGeneratedCreds(
          `Password updated for ${loginIdToReset} -> New Password: ${nextPwd.trim()}`
        );
      } catch (err) {
        setGeneratedCreds(
          `Failed to reset password: ${err instanceof Error ? err.message : 'Server error'}`
        );
      }
    } else {
      setGeneratedCreds(
        `Demo Password updated for ${loginIdToReset} -> New Password: ${nextPwd.trim()}`
      );
    }
  }

  async function handleAddBank(e: React.FormEvent) {
    e.preventDefault();
    if (!bankName.trim() || !bankCode.trim()) return;
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const res = await fetch(`${API_BASE_URL}/admin/banks`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${adminUser.token}`,
          },
          body: JSON.stringify({
            name: bankName.trim(),
            code: bankCode.trim().toUpperCase(),
            roleTitle: bankRole.trim() || 'Retail Banking Officer Track',
            description: 'Custom banking training and recruitment track.',
          }),
        });
        if (res.ok) {
          await loadLiveBanksAndModules(adminUser.token);
        }
      } catch {
        return;
      }
    } else {
      const created: Bank = {
        id: `bank-${Date.now()}`,
        name: bankName.trim(),
        code: bankCode.trim().toUpperCase(),
        roleTitle: bankRole.trim() || 'Retail Banking Officer Track',
        description: 'Custom banking training and recruitment track.',
      };
      setBanks((prev) => [...prev, created]);
    }
    setBankName('');
    setBankCode('');
    setBankRole('');
  }

  async function loadLiveBanksAndModules(token: string) {
    try {
      const headers = { Authorization: `Bearer ${token}` };
      const [banksRes, modsRes, candsRes, groomRes, nismRes, mocksRes, mqRes] =
        await Promise.all([
          fetch(`${API_BASE_URL}/admin/banks`, { headers }),
          fetch(`${API_BASE_URL}/admin/modules`, { headers }),
          fetch(`${API_BASE_URL}/admin/candidates`, { headers }),
          fetch(`${API_BASE_URL}/admin/reviews/grooming?status=PENDING`, {
            headers,
          }),
          fetch(`${API_BASE_URL}/admin/reviews/nism?status=PENDING`, {
            headers,
          }),
          fetch(`${API_BASE_URL}/admin/mock-interviews`, { headers }),
          fetch(`${API_BASE_URL}/admin/mock-questions`, { headers }),
        ]);

      if (banksRes.ok) {
        const liveBanks = (await banksRes.json()) as Bank[];
        setBanks(liveBanks);
        if (liveBanks.length > 0) {
          setNewBankId(liveBanks[0].id);
          setModBankId(liveBanks[0].id);
          setMqBankId(liveBanks[0].id);
        }
      }
      if (modsRes.ok) {
        const liveMods = (await modsRes.json()) as Array<{
          id: string;
          bank: { name: string };
          dayNumber: number;
          dayTitle?: string;
          category:
            | 'BANK_PREP'
            | 'SELF_INTRO_GUIDE'
            | 'GROOMING_GUIDE'
            | 'NISM_MATERIAL';
          contentType: 'VIDEO' | 'PDF';
          title: string;
          s3Key: string;
          pdfS3Key?: string;
          thumbnailS3Key?: string;
          demoQuestion?: string;
          demoOptionA?: string;
          demoOptionB?: string;
          demoOptionC?: string;
          demoOptionD?: string;
          demoCorrectIndex?: number;
          demoQuestionsJson?: string;
        }>;
        const apiOrigin = API_BASE_URL.replace(/\/api\/v1$/, '');
        setContentItems(
          liveMods.map((m) => {
            const parsedQs = parseDemoQuestionsFromServer(m);
            return {
              id: m.id,
              bankName: m.bank?.name ?? 'HDFC Bank',
              dayNumber: m.dayNumber,
              dayTitle: m.dayTitle,
              category: m.category,
              contentType: m.contentType,
              title: m.title,
              mediaUrl: m.s3Key.startsWith('/')
                ? `${apiOrigin}${m.s3Key}`
                : m.s3Key,
              pdfUrl: m.pdfS3Key
                ? m.pdfS3Key.startsWith('/')
                  ? `${apiOrigin}${m.pdfS3Key}`
                  : m.pdfS3Key
                : m.contentType === 'PDF'
                ? m.s3Key.startsWith('/')
                  ? `${apiOrigin}${m.s3Key}`
                  : m.s3Key
                : undefined,
              thumbnailUrl: m.thumbnailS3Key
                ? m.thumbnailS3Key.startsWith('/')
                  ? `${apiOrigin}${m.thumbnailS3Key}`
                  : m.thumbnailS3Key
                : undefined,
              demoQuestion: parsedQs[0]?.question ?? m.demoQuestion,
              demoOptionA: parsedQs[0]?.optionA ?? m.demoOptionA,
              demoOptionB: parsedQs[0]?.optionB ?? m.demoOptionB,
              demoOptionC: parsedQs[0]?.optionC ?? m.demoOptionC,
              demoOptionD: parsedQs[0]?.optionD ?? m.demoOptionD,
              demoCorrectIndex: parsedQs[0]?.correctIndex ?? m.demoCorrectIndex,
              demoQuestions: parsedQs,
            };
          })
        );
      }
      if (candsRes.ok) {
        const liveCands = (await candsRes.json()) as Array<{
          id: string;
          user: {
            loginId: string;
            fullName: string;
            email?: string;
            phone?: string;
          };
          bank: { id: string; name: string };
          currentStage: CandidateRecord['currentStage'];
          readinessStatus: CandidateRecord['readinessStatus'];
          overallScore?: number;
          bankPrepCompleted?: boolean;
          completedModuleIds?: string;
          selfIntroScript?: string;
        }>;
        setCandidates(
          liveCands.map((c) => ({
            id: c.id,
            loginId: c.user?.loginId ?? '',
            fullName: c.user?.fullName ?? '',
            email: c.user?.email ?? '',
            phone: c.user?.phone ?? '',
            bankId: c.bank?.id ?? '',
            bankName: c.bank?.name ?? '',
            currentStage: c.currentStage,
            readinessStatus: c.readinessStatus,
            overallScore: c.overallScore,
            bankPrepCompleted: Boolean(c.bankPrepCompleted),
            completedModuleIds: c.completedModuleIds
              ? c.completedModuleIds
                  .split(',')
                  .map((s) => s.trim())
                  .filter(Boolean)
              : [],
            selfIntroScript: c.selfIntroScript,
          }))
        );
      }
      if (groomRes.ok) {
        const liveGroom = (await groomRes.json()) as Array<{
          id: string;
          candidate: {
            id: string;
            user: { fullName: string; loginId: string; phone?: string };
            bank: { name: string };
          };
          videoS3Key: string;
          reviewStatus: GroomingReviewItem['status'];
          score?: number;
          reviewerRemarks?: string;
          submittedAt: string;
        }>;
        setGroomingQueue(
          liveGroom.map((g) => ({
            id: g.id,
            candidateId: g.candidate?.id ?? '',
            candidateName: g.candidate?.user?.fullName ?? '',
            loginId: formatCandidateMobileLogin(
              g.candidate?.user?.loginId,
              g.candidate?.user?.phone
            ),
            bankName: g.candidate?.bank?.name ?? '',
            videoS3Key: g.videoS3Key,
            status: g.reviewStatus,
            score: g.score,
            remarks: g.reviewerRemarks,
            submittedAt: g.submittedAt,
          }))
        );
      }
      if (nismRes.ok) {
        const liveNism = (await nismRes.json()) as Array<{
          id: string;
          candidate: {
            id: string;
            user: { fullName: string; loginId: string; phone?: string };
            bank: { name: string };
          };
          screenshotS3Key: string;
          certificateNo?: string;
          claimedScore?: number;
          verifiedScore?: number;
          verificationStatus: NismReviewItem['status'];
          reviewerRemarks?: string;
          submittedAt: string;
        }>;
        setNismQueue(
          liveNism.map((n) => ({
            id: n.id,
            candidateId: n.candidate?.id ?? '',
            candidateName: n.candidate?.user?.fullName ?? '',
            loginId: formatCandidateMobileLogin(
              n.candidate?.user?.loginId,
              n.candidate?.user?.phone
            ),
            bankName: n.candidate?.bank?.name ?? '',
            screenshotS3Key: n.screenshotS3Key,
            certificateNo: n.certificateNo ?? '',
            claimedScore: n.claimedScore ?? 0,
            verifiedScore: n.verifiedScore,
            status: n.verificationStatus,
            remarks: n.reviewerRemarks,
            submittedAt: n.submittedAt,
          }))
        );
      }
      if (mocksRes.ok) {
        const apiOrigin = API_BASE_URL.replace(/\/api\/v1$/, '');
        const liveMocks = (await mocksRes.json()) as Array<{
          id: string;
          candidate?: {
            user?: { fullName?: string; loginId?: string; phone?: string };
            bank?: { name?: string };
          };
          evaluationMode?: string;
          communicationScore?: number;
          domainScore?: number;
          confidenceScore?: number;
          overallScore?: number;
          passed?: boolean;
          feedback?: string;
          recordingUrl?: string;
          completedAt?: string;
        }>;
        setMockRecordings(
          liveMocks.map((m) => ({
            id: m.id,
            candidateName: m.candidate?.user?.fullName ?? 'Candidate',
            loginId: formatCandidateMobileLogin(
              m.candidate?.user?.loginId,
              m.candidate?.user?.phone
            ),
            bankName: m.candidate?.bank?.name ?? 'HDFC Bank',
            evaluationMode: m.evaluationMode ?? 'OLLAMA',
            communicationScore: Number(m.communicationScore ?? 0),
            domainScore: Number(m.domainScore ?? 0),
            confidenceScore: Number(m.confidenceScore ?? 0),
            overallScore: Number(m.overallScore ?? 0),
            passed: Boolean(m.passed),
            feedback: m.feedback,
            recordingUrl: m.recordingUrl
              ? m.recordingUrl.startsWith('/')
                ? `${apiOrigin}${m.recordingUrl}`
                : m.recordingUrl
              : undefined,
            completedAt: m.completedAt ?? '',
          }))
        );
      }
      if (mqRes.ok) {
        const liveQs = (await mqRes.json()) as Array<{
          id: string;
          bank?: { id?: string; name?: string };
          category?: string;
          questionText?: string;
          sampleAnswer?: string;
          sequenceOrder?: number;
        }>;
        setMockQuestions(
          liveQs.map((q) => ({
            id: q.id,
            bankId: q.bank?.id ?? '',
            bankName: q.bank?.name ?? 'HDFC Bank',
            category: q.category ?? 'Banking & HR',
            questionText: q.questionText ?? '',
            sampleAnswer: q.sampleAnswer ?? '',
            sequenceOrder: q.sequenceOrder ?? 1,
          }))
        );
      }
    } catch {
      // Keep current state if unreachable
    }
  }

  async function handleSelectModuleFile(file: File | null) {
    setSelectedFile(file);
    if (!file) {
      if (!customThumbFile) {
        setAutoThumbFile(null);
        setThumbPreviewUrl(null);
      }
      return;
    }
    setModType('VIDEO');
    const autoThumb = await extractAutoVideoThumbnail(file);
    setAutoThumbFile(autoThumb);
    if (!customThumbFile && autoThumb) {
      setThumbPreviewUrl(URL.createObjectURL(autoThumb));
    }
  }

  function handleSelectCustomThumbnail(file: File | null) {
    setCustomThumbFile(file);
    if (file) {
      setThumbPreviewUrl(URL.createObjectURL(file));
    } else if (autoThumbFile) {
      setThumbPreviewUrl(URL.createObjectURL(autoThumbFile));
    } else {
      setThumbPreviewUrl(null);
    }
  }

  async function handleUploadExistingThumbnail(moduleId: string, file: File | null) {
    if (!file) return;
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const fd = new FormData();
        fd.append('thumbnail', file);
        const res = await fetch(`${API_BASE_URL}/admin/modules/${moduleId}/thumbnail`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${adminUser.token}` },
          body: fd,
        });
        if (!res.ok) throw new Error(`Status ${res.status}`);
        await loadLiveBanksAndModules(adminUser.token);
        setUploadStatus('Video thumbnail updated and published to Candidate App!');
      } catch (err) {
        setUploadStatus(
          `Thumbnail update failed: ${err instanceof Error ? err.message : 'Server error'}`
        );
      }
    } else {
      const localUrl = URL.createObjectURL(file);
      setContentItems((prev) =>
        prev.map((m) => (m.id === moduleId ? { ...m, thumbnailUrl: localUrl } : m))
      );
      setUploadStatus('Video thumbnail updated (Demo Mode).');
    }
  }

  async function handleUploadExistingPdf(moduleId: string, file: File | null) {
    if (!file) return;
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const fd = new FormData();
        fd.append('pdfFile', file);
        const res = await fetch(`${API_BASE_URL}/admin/modules/${moduleId}/pdf`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${adminUser.token}` },
          body: fd,
        });
        if (!res.ok) throw new Error(`Status ${res.status}`);
        await loadLiveBanksAndModules(adminUser.token);
        setUploadStatus(`PDF Notes "${file.name}" attached and live in Candidate App!`);
      } catch (err) {
        setUploadStatus(
          `PDF upload failed: ${err instanceof Error ? err.message : 'Server error'}`
        );
      }
    } else {
      const localUrl = URL.createObjectURL(file);
      setContentItems((prev) =>
        prev.map((m) => (m.id === moduleId ? { ...m, pdfUrl: localUrl } : m))
      );
      setUploadStatus(`PDF Notes "${file.name}" attached (Demo Mode).`);
    }
  }

  async function handleAddContent(e: React.FormEvent) {
    e.preventDefault();
    if (!modTitle.trim() || (!selectedFile && !selectedPdfFile)) {
      setUploadStatus(
        'Please enter a Lesson Title and choose a Video Lecture and/or PDF Study Notes.'
      );
      return;
    }

    setIsUploadingFile(true);
    setUploadStatus(null);
    const effectiveType: 'VIDEO' | 'PDF' = selectedFile ? 'VIDEO' : 'PDF';

    const validQuestions =
      modCategory === 'BANK_PREP'
        ? modDemoQuestions
            .map((q) => ({
              question: q.question.trim(),
              optionA: q.optionA.trim(),
              optionB: q.optionB.trim(),
              optionC: q.optionC.trim(),
              optionD: q.optionD.trim(),
              correctIndex: Number(q.correctIndex) || 0,
            }))
            .filter(
              (q) =>
                q.question.length > 0 &&
                [q.optionA, q.optionB, q.optionC, q.optionD].filter(
                  (o) => o.length > 0
                ).length >= 2
            )
        : [];

    try {
      if (adminUser?.mode === 'LIVE' && adminUser.token) {
        const formData = new FormData();
        formData.append('bankId', modBankId);
        formData.append('category', modCategory);
        formData.append('dayNumber', String(Math.max(1, Number(modDay) || 1)));
        if (modCategory === 'BANK_PREP' && modDayTitle.trim()) {
          formData.append('dayTitle', modDayTitle.trim());
        }
        formData.append('title', modTitle.trim());
        formData.append('contentType', effectiveType);
        if (validQuestions.length > 0) {
          const first = validQuestions[0];
          formData.append('demoQuestion', first.question);
          formData.append('demoOptionA', first.optionA);
          formData.append('demoOptionB', first.optionB);
          formData.append('demoOptionC', first.optionC);
          if (first.optionD) formData.append('demoOptionD', first.optionD);
          formData.append('demoCorrectIndex', String(first.correctIndex));
          formData.append('demoQuestionsJson', JSON.stringify(validQuestions));
        }
        if (selectedFile) {
          formData.append('file', selectedFile);
        }
        if (selectedPdfFile) {
          formData.append('pdfFile', selectedPdfFile);
        }
        const thumbToUpload = selectedFile
          ? customThumbFile ?? autoThumbFile
          : null;
        if (thumbToUpload) {
          formData.append('thumbnail', thumbToUpload);
        }

        const res = await fetch(`${API_BASE_URL}/admin/modules/upload`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${adminUser.token}` },
          body: formData,
        });
        if (!res.ok) throw new Error('Upload failed on backend');
        await loadLiveBanksAndModules(adminUser.token);
        const parts = [
          selectedFile ? `Video "${selectedFile.name}"` : null,
          selectedPdfFile ? `PDF "${selectedPdfFile.name}"` : null,
          validQuestions.length > 0
            ? `${validQuestions.length} Quiz Question(s)`
            : null,
        ].filter(Boolean);
        setUploadStatus(`Uploaded ${parts.join(' + ')} and published to Candidate App!`);
      } else {
        const bank = banks.find((b) => b.id === modBankId) ?? banks[0];
        const vidUrl = selectedFile ? URL.createObjectURL(selectedFile) : '';
        const pdfBlobUrl = selectedPdfFile
          ? URL.createObjectURL(selectedPdfFile)
          : undefined;
        const activeThumb = selectedFile
          ? customThumbFile ?? autoThumbFile
          : null;
        const first = validQuestions[0];
        setContentItems((prev) => [
          {
            id: `mod-${Date.now()}`,
            bankName: bank.name,
            dayNumber: Math.max(1, Number(modDay) || 1),
            dayTitle:
              modCategory === 'BANK_PREP' && modDayTitle.trim()
                ? modDayTitle.trim()
                : undefined,
            category: modCategory,
            contentType: effectiveType,
            title: modTitle.trim(),
            mediaUrl: vidUrl || pdfBlobUrl || '',
            pdfUrl: pdfBlobUrl,
            thumbnailUrl: activeThumb ? URL.createObjectURL(activeThumb) : undefined,
            demoQuestion: first?.question,
            demoOptionA: first?.optionA || undefined,
            demoOptionB: first?.optionB || undefined,
            demoOptionC: first?.optionC || undefined,
            demoOptionD: first?.optionD || undefined,
            demoCorrectIndex: first?.correctIndex ?? 0,
            demoQuestions: validQuestions,
          },
          ...prev,
        ]);
        setUploadStatus('Lesson published (Demo Mode preview ready).');
      }
      setModTitle('');
      setSelectedFile(null);
      setSelectedPdfFile(null);
      setCustomThumbFile(null);
      setAutoThumbFile(null);
      setThumbPreviewUrl(null);
      setModDemoQuestions([{ ...EMPTY_DEMO_QUESTION }]);
      setShowUploadModal(false);
    } catch (err) {
      setUploadStatus(err instanceof Error ? err.message : 'Upload error');
    } finally {
      setIsUploadingFile(false);
    }
  }

  // Auto-scroll to the Edit Lesson / Edit Question panel as soon as it opens.
  useEffect(() => {
    const targetId = editingModuleId
      ? 'edit-lesson-panel'
      : editingDemoId
        ? 'edit-demo-panel'
        : null;
    if (!targetId) return;
    const t = window.setTimeout(() => {
      document
        .getElementById(targetId)
        ?.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }, 60);
    return () => window.clearTimeout(t);
  }, [editingModuleId, editingDemoId]);

  function startEditModule(item: TrainingContentItem) {
    setEditingDemoId(null);
    setEditingModuleId(item.id);
    setEditModCategory(item.category);
    setEditModDay(String(item.dayNumber));
    setEditModDayTitle(item.dayTitle ?? '');
    setEditModTitle(item.title);
    setEditVideoFile(null);
    setEditPdfFile(null);
  }

  async function handleSaveEditModule(e: React.FormEvent) {
    e.preventDefault();
    if (!editingModuleId || !editModTitle.trim()) return;
    setSavingEditModule(true);
    try {
      const payload = {
        category: editModCategory,
        dayNumber: Math.max(1, Number(editModDay) || 1),
        dayTitle: editModCategory === 'BANK_PREP' ? editModDayTitle.trim() : '',
        title: editModTitle.trim(),
      };

      if (adminUser?.mode === 'LIVE' && adminUser.token) {
        const res = await fetch(
          `${API_BASE_URL}/admin/modules/${editingModuleId}`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify(payload),
          }
        );
        if (!res.ok) throw new Error(`Update failed (${res.status})`);

        if (editVideoFile) {
          const vfd = new FormData();
          vfd.append('file', editVideoFile);
          const autoThumb = await extractAutoVideoThumbnail(editVideoFile);
          if (autoThumb) vfd.append('thumbnail', autoThumb);
          const vRes = await fetch(
            `${API_BASE_URL}/admin/modules/${editingModuleId}/video`,
            {
              method: 'POST',
              headers: { Authorization: `Bearer ${adminUser.token}` },
              body: vfd,
            }
          );
          if (!vRes.ok) throw new Error(`Video upload failed (${vRes.status})`);
        }

        if (editPdfFile) {
          const pfd = new FormData();
          pfd.append('pdfFile', editPdfFile);
          const pRes = await fetch(
            `${API_BASE_URL}/admin/modules/${editingModuleId}/pdf`,
            {
              method: 'POST',
              headers: { Authorization: `Bearer ${adminUser.token}` },
              body: pfd,
            }
          );
          if (!pRes.ok) throw new Error(`PDF upload failed (${pRes.status})`);
        }

        await loadLiveBanksAndModules(adminUser.token);
        setUploadStatus(`Lesson "${payload.title}" updated successfully!`);
      } else {
        setContentItems((prev) =>
          prev.map((m) =>
            m.id === editingModuleId
              ? {
                  ...m,
                  category: payload.category,
                  dayNumber: payload.dayNumber,
                  dayTitle: payload.dayTitle || undefined,
                  title: payload.title,
                  contentType: editVideoFile ? 'VIDEO' : m.contentType,
                  mediaUrl: editVideoFile
                    ? URL.createObjectURL(editVideoFile)
                    : m.mediaUrl,
                  pdfUrl: editPdfFile
                    ? URL.createObjectURL(editPdfFile)
                    : m.pdfUrl,
                }
              : m
          )
        );
        setUploadStatus(`Lesson "${payload.title}" updated (Demo Mode).`);
      }
      setEditingModuleId(null);
    } catch (err) {
      setUploadStatus(
        `Failed to update lesson: ${err instanceof Error ? err.message : 'Server error'}`
      );
    } finally {
      setSavingEditModule(false);
    }
  }

  function startEditDemoQuestion(item: TrainingContentItem) {
    setEditingModuleId(null);
    setEditingDemoId(item.id);
    if (item.demoQuestions && item.demoQuestions.length > 0) {
      setEditDemoQuestions(item.demoQuestions.map((q) => ({ ...q })));
    } else if (item.demoQuestion && item.demoQuestion.trim()) {
      setEditDemoQuestions([
        {
          question: item.demoQuestion,
          optionA: item.demoOptionA ?? '',
          optionB: item.demoOptionB ?? '',
          optionC: item.demoOptionC ?? '',
          optionD: item.demoOptionD ?? '',
          correctIndex: item.demoCorrectIndex ?? 0,
        },
      ]);
    } else {
      setEditDemoQuestions([{ ...EMPTY_DEMO_QUESTION }]);
    }
  }

  async function handleSaveDemoQuestion(e: React.FormEvent) {
    e.preventDefault();
    if (!editingDemoId) return;
    setSavingDemoQ(true);
    try {
      const cleaned = editDemoQuestions
        .map((q) => ({
          question: q.question.trim(),
          optionA: q.optionA.trim(),
          optionB: q.optionB.trim(),
          optionC: q.optionC.trim(),
          optionD: q.optionD.trim(),
          correctIndex: Number(q.correctIndex) || 0,
        }))
        .filter(
          (q) =>
            q.question.length > 0 &&
            [q.optionA, q.optionB, q.optionC, q.optionD].filter(
              (o) => o.length > 0
            ).length >= 2
        );
      const first = cleaned[0];
      const payload = {
        demoQuestion: first?.question ?? '',
        demoOptionA: first?.optionA ?? '',
        demoOptionB: first?.optionB ?? '',
        demoOptionC: first?.optionC ?? '',
        demoOptionD: first?.optionD || null,
        demoCorrectIndex: first?.correctIndex ?? 0,
        questions: cleaned,
        demoQuestionsJson: JSON.stringify(cleaned),
      };
      if (adminUser?.mode === 'LIVE' && adminUser.token) {
        const res = await fetch(
          `${API_BASE_URL}/admin/modules/${editingDemoId}/demo-question`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify(payload),
          }
        );
        if (!res.ok) throw new Error('Failed to save demo questions');
        await loadLiveBanksAndModules(adminUser.token);
      } else {
        setContentItems((prev) =>
          prev.map((m) =>
            m.id === editingDemoId
              ? {
                  ...m,
                  demoQuestion: first?.question || undefined,
                  demoOptionA: first?.optionA || undefined,
                  demoOptionB: first?.optionB || undefined,
                  demoOptionC: first?.optionC || undefined,
                  demoOptionD: first?.optionD || undefined,
                  demoCorrectIndex: first?.correctIndex ?? 0,
                  demoQuestions: cleaned,
                }
              : m
          )
        );
      }
      setEditingDemoId(null);
      setUploadStatus(
        cleaned.length > 0
          ? `Saved ${cleaned.length} Lesson Demo Question(s) & published to Candidate App!`
          : 'Cleared Lesson Demo Questions.'
      );
    } catch (err) {
      setUploadStatus(err instanceof Error ? err.message : 'Save failed');
    } finally {
      setSavingDemoQ(false);
    }
  }

  async function handleDeleteContent(id: string) {
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      await fetch(`${API_BASE_URL}/admin/modules/${id}`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${adminUser.token}` },
      });
    }
    setContentItems((prev) => prev.filter((item) => item.id !== id));
  }

  async function handleAddMockQuestion(e: React.FormEvent) {
    e.preventDefault();
    if (!mqText.trim()) return;
    setMqStatus(null);
    try {
      if (adminUser?.mode === 'LIVE' && adminUser.token) {
        const res = await fetch(`${API_BASE_URL}/admin/mock-questions`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${adminUser.token}`,
          },
          body: JSON.stringify({
            bankId: mqBankId,
            category: mqCategory,
            questionText: mqText.trim(),
            sampleAnswer: mqAnswer.trim() || undefined,
          }),
        });
        if (!res.ok) throw new Error('Failed to save question');
        await loadLiveBanksAndModules(adminUser.token);
      } else {
        const bank = banks.find((b) => b.id === mqBankId) ?? banks[0];
        setMockQuestions((prev) => [
          ...prev,
          {
            id: `mq-${Date.now()}`,
            bankId: bank.id,
            bankName: bank.name,
            category: mqCategory,
            questionText: mqText.trim(),
            sampleAnswer: mqAnswer.trim(),
            sequenceOrder: prev.length + 1,
          },
        ]);
      }
      setMqText('');
      setMqAnswer('');
      setMqStatus('AI Interview Question & Preparation Answer saved!');
    } catch (err) {
      setMqStatus(err instanceof Error ? err.message : 'Save failed');
    }
  }

  async function handleDeleteMockQuestion(id: string) {
    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      await fetch(`${API_BASE_URL}/admin/mock-questions/${id}`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${adminUser.token}` },
      });
    }
    setMockQuestions((prev) => prev.filter((q) => q.id !== id));
  }

  async function handleGroomingDecision(item: GroomingReviewItem, approve: boolean) {
    const score = Number(groomingScores[item.id] ?? 88);
    const remarks = approve
      ? 'Dress code, posture & lighting approved.'
      : 'Please re-upload in crisp formal banking attire.';

    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const res = await fetch(
          `${API_BASE_URL}/admin/reviews/grooming/${item.id}`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify({
              approve,
              score: approve ? score : null,
              remarks,
            }),
          }
        );
        if (res.ok) {
          await loadLiveBanksAndModules(adminUser.token);
          return;
        }
      } catch {
        return;
      }
    }

    setGroomingQueue((prev) =>
      prev.map((g) =>
        g.id === item.id
          ? {
              ...g,
              status: approve ? 'APPROVED' : 'REJECTED',
              score: approve ? score : undefined,
              remarks,
            }
          : g
      )
    );
    if (approve) {
      setCandidates((prev) =>
        prev.map((c) =>
          c.id === item.candidateId
            ? { ...c, groomingScore: score, currentStage: 'NISM' }
            : c
        )
      );
    }
  }

  async function handleNismDecision(item: NismReviewItem, approve: boolean) {
    const verifiedScore = Number(nismScores[item.id] ?? item.claimedScore);
    const remarks = approve
      ? 'NISM scorecard verified.'
      : 'Screenshot unclear — please re-upload.';

    if (adminUser?.mode === 'LIVE' && adminUser.token) {
      try {
        const res = await fetch(
          `${API_BASE_URL}/admin/reviews/nism/${item.id}`,
          {
            method: 'PATCH',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${adminUser.token}`,
            },
            body: JSON.stringify({
              approve,
              score: approve ? verifiedScore : null,
              remarks,
            }),
          }
        );
        if (res.ok) {
          await loadLiveBanksAndModules(adminUser.token);
          return;
        }
      } catch {
        return;
      }
    }

    setNismQueue((prev) =>
      prev.map((n) =>
        n.id === item.id
          ? {
              ...n,
              status: approve ? 'APPROVED' : 'REJECTED',
              verifiedScore: approve ? verifiedScore : undefined,
              remarks,
            }
          : n
      )
    );

    if (approve) {
      setCandidates((prev) =>
        prev.map((c) => {
          if (c.id !== item.candidateId) return c;
          const assess = c.assessmentScore ?? 85;
          const mock = c.mockScore ?? 82;
          const grooming = c.groomingScore ?? 88;
          const overall = Number(
            (
              0.25 * assess +
              0.3 * mock +
              0.2 * grooming +
              0.25 * verifiedScore
            ).toFixed(1)
          );
          const ready = overall >= 70;
          const bankCode =
            banks.find((b) => b.id === c.bankId)?.code ?? 'HDFC';
          return {
            ...c,
            nismScore: verifiedScore,
            overallScore: overall,
            currentStage: ready ? 'COMPLETED' : 'NISM',
            readinessStatus: ready ? 'INTERVIEW_READY' : 'IN_PROGRESS',
            certificateCode: ready
              ? `FIC-${bankCode}-2026-${String(Math.floor(10000 + Math.random() * 89999))}`
              : undefined,
          };
        })
      );
    }
  }

  // Public Google Play Store Privacy Policy Page (/privacy or ?privacy=1)
  if (
    typeof window !== 'undefined' &&
    (window.location.pathname.toLowerCase().startsWith('/privacy') ||
      window.location.search.toLowerCase().includes('privacy'))
  ) {
    return (
      <div
        style={{
          minHeight: '100vh',
          background: '#f8fafc',
          padding: '36px 18px',
          fontFamily: 'Inter, system-ui, -apple-system, sans-serif',
          color: '#0f172a',
        }}
      >
        <div
          style={{
            maxWidth: 820,
            margin: '0 auto',
            background: '#ffffff',
            borderRadius: 20,
            border: '1px solid #e2e8f0',
            padding: '32px 28px',
            boxShadow: '0 10px 28px rgba(15,23,42,0.06)',
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 14, marginBottom: 20 }}>
            <img
              src="/fic-logo.png"
              alt="Forge India Connect"
              style={{ width: 52, height: 52, borderRadius: 12, objectFit: 'cover' }}
            />
            <div>
              <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>
                Privacy Policy — FIC Banking Training
              </h1>
              <div style={{ fontSize: 13, color: '#64748b', marginTop: 2 }}>
                Forge India Connect Pvt. Ltd. • Effective Date: December 2026
              </div>
            </div>
          </div>

          <p style={{ fontSize: 14, lineHeight: 1.65, color: '#334155' }}>
            <strong>FIC Banking Training</strong> (&quot;the App&quot;) is operated by{' '}
            <strong>Forge India Connect</strong> to provide structured banking &amp;
            insurance recruitment readiness, video lectures, PDF study materials,
            assessments, and AI mock interview training for enrolled candidates.
          </p>

          <h3 style={{ fontSize: 16, marginTop: 22, marginBottom: 6 }}>
            1. Information We Collect
          </h3>
          <ul style={{ fontSize: 14, lineHeight: 1.7, color: '#334155', paddingLeft: 20 }}>
            <li>
              <strong>Account &amp; Profile Details:</strong> Candidate full name,
              registered mobile number (used as login ID), optional email address,
              assigned partner bank track, and course completion progress.
            </li>
            <li>
              <strong>Camera &amp; Microphone (User-Initiated Only):</strong> Accessed
              strictly during the AI Video Mock Interview and Grooming Video
              Submission stages when initiated by the candidate, so training
              coordinators can review interview readiness and provide feedback.
            </li>
            <li>
              <strong>Certification Documents:</strong> Candidate-uploaded NISM
              scorecard images for coordinator verification and FIC Readiness
              Certificate generation.
            </li>
          </ul>

          <h3 style={{ fontSize: 16, marginTop: 22, marginBottom: 6 }}>
            2. How We Use Information
          </h3>
          <p style={{ fontSize: 14, lineHeight: 1.65, color: '#334155' }}>
            Collected data is used exclusively to deliver banking training lessons,
            evaluate assessments and mock interviews, verify grooming and NISM
            submissions, and issue official FIC Training Readiness Certificates. We{' '}
            <strong>do not sell, rent, or share</strong> candidate data with
            third-party advertisers.
          </p>

          <h3 style={{ fontSize: 16, marginTop: 22, marginBottom: 6 }}>
            3. Data Security &amp; Retention
          </h3>
          <p style={{ fontSize: 14, lineHeight: 1.65, color: '#334155' }}>
            All network communication is encrypted over HTTPS/TLS with JWT
            authentication and BCrypt-hashed passwords. Candidates may request
            account or recording deletion at any time through their Forge India
            Connect training coordinator.
          </p>

          <h3 style={{ fontSize: 16, marginTop: 22, marginBottom: 6 }}>
            4. Contact &amp; Data Deletion Requests
          </h3>
          <p style={{ fontSize: 14, lineHeight: 1.65, color: '#334155', marginBottom: 0 }}>
            For privacy inquiries or account/data deletion requests, contact{' '}
            <strong>Forge India Connect Support</strong> at{' '}
            <a href="mailto:support@forgeindiaconnect.in" style={{ color: '#1d4ed8' }}>
              support@forgeindiaconnect.in
            </a>
            .
          </p>
        </div>
      </div>
    );
  }

  if (!adminUser) {
    return (
      <div className="login-shell">
        <div className="login-brand-pane">
          <div className="login-brand-top">
            <img
              src="/fic-logo.png"
              alt="Forge India Connect"
              className="login-brand-logo"
            />
            <div>
              <div style={{ fontSize: 17, fontWeight: 800, letterSpacing: '-0.01em' }}>
                Forge India Connect
              </div>
              <div style={{ fontSize: 12.5, color: 'rgba(255,255,255,0.72)' }}>
                FIC Banking Training Platform
              </div>
            </div>
          </div>

          <div className="login-brand-hero">
            <div className="login-brand-badge">
              <ShieldCheck size={14} /> Enterprise Admin Console
            </div>
            <h1>Banking Training &amp; Recruitment Control Center</h1>
            <p>
              Onboard banking candidates, publish study lessons &amp; interview Q&amp;A
              banks, watch live AI video interviews, and issue verified readiness
              certificates.
            </p>

            <div className="login-feature-list">
              <div className="login-feature-item">
                <div className="login-feature-icon">
                  <Video size={17} />
                </div>
                <div>
                  <strong>Live AI Video Interview Monitor</strong>
                  <span>Watch candidate WebRTC camera &amp; full recorded sessions</span>
                </div>
              </div>
              <div className="login-feature-item">
                <div className="login-feature-icon">
                  <BookOpen size={17} />
                </div>
                <div>
                  <strong>Multi-Bank Curriculum &amp; Q&amp;A Studio</strong>
                  <span>Manage videos, PDFs, demo checks &amp; interview model answers</span>
                </div>
              </div>
              <div className="login-feature-item">
                <div className="login-feature-icon">
                  <Award size={17} />
                </div>
                <div>
                  <strong>Grooming &amp; NISM Verification</strong>
                  <span>Approve submissions and unlock QR-verified certificates</span>
                </div>
              </div>
            </div>
          </div>

          <div className="login-server-pill">
            <span
              style={{
                width: 8,
                height: 8,
                borderRadius: '50%',
                background: serverOnline ? '#22c55e' : '#f59e0b',
                boxShadow: serverOnline
                  ? '0 0 0 3px rgba(34,197,94,0.22)'
                  : '0 0 0 3px rgba(245,158,11,0.22)',
              }}
            />
            {serverOnline
              ? 'Cloud API Online • Ready for Sign In'
              : 'Connecting to Cloud API...'}
          </div>
        </div>

        <div className="login-form-pane">
          <div className="login-card">
            <div style={{ marginBottom: 24 }}>
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 12,
                  marginBottom: 14,
                }}
              >
                <img
                  src="/fic-logo.png"
                  alt="Forge India Connect"
                  style={{
                    width: 44,
                    height: 44,
                    borderRadius: 11,
                    objectFit: 'cover',
                    border: '1px solid #e2e8f0',
                  }}
                />
                <div>
                  <h2 style={{ fontSize: 22, fontWeight: 800, color: '#0f172a' }}>
                    Admin Sign In
                  </h2>
                  <p style={{ fontSize: 13, color: '#64748b' }}>
                    Sign in with your FIC administrator credentials
                  </p>
                </div>
              </div>
            </div>

            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (!isLoggingIn) void handleLogin(true);
              }}
              className="stack"
              style={{ gap: 15 }}
            >
              <div>
                <label className="login-field-label" htmlFor="admin-login-id">
                  Admin Login ID
                </label>
                <input
                  id="admin-login-id"
                  className="input"
                  style={{ width: '100%', height: 44 }}
                  placeholder="e.g. ADMIN-FIC-01"
                  autoComplete="username"
                  value={loginId}
                  onChange={(e) => setLoginId(e.target.value)}
                  disabled={isLoggingIn}
                />
              </div>

              <div>
                <label className="login-field-label" htmlFor="admin-password">
                  Password
                </label>
                <div className="login-pwd-wrap">
                  <input
                    id="admin-password"
                    className="input"
                    style={{ height: 44 }}
                    type={showPassword ? 'text' : 'password'}
                    placeholder="Enter administrator password"
                    autoComplete="current-password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    disabled={isLoggingIn}
                  />
                  <button
                    type="button"
                    className="login-pwd-toggle"
                    onClick={() => setShowPassword((v) => !v)}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                  >
                    {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
                  </button>
                </div>
              </div>

              {loginError && (
                <div
                  style={{
                    background: '#fef2f2',
                    border: '1px solid #fecaca',
                    color: '#b91c1c',
                    padding: '10px 12px',
                    borderRadius: 10,
                    fontSize: 12.5,
                    fontWeight: 500,
                    lineHeight: 1.4,
                  }}
                >
                  {loginError}
                </div>
              )}

              <button
                type="submit"
                className="login-submit-btn"
                disabled={isLoggingIn}
                style={{ marginTop: 4 }}
              >
                {isLoggingIn ? (
                  <>
                    <Loader2 size={18} className="spin-icon" />
                    Signing in...
                  </>
                ) : (
                  'Sign In to Admin Portal'
                )}
              </button>
            </form>

            <p
              style={{
                marginTop: 22,
                textAlign: 'center',
                fontSize: 12,
                color: '#94a3b8',
              }}
            >
              Secured Operations Console • Powered by Forge India Connect
            </p>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="layout">
      <aside className="sidebar">
        <div className="brand">
          <img
            src="/fic-logo.png"
            alt="Forge India Connect"
            style={{
              width: 34,
              height: 34,
              borderRadius: 9,
              objectFit: 'cover',
              flexShrink: 0,
            }}
          />
          <div style={{ minWidth: 0 }}>
            <h1>FIC Admin</h1>
            <span>
              <i className="status-dot" />
              {adminUser.mode} • {adminUser.loginId}
            </span>
          </div>
        </div>

        <div className="nav-scroll">
          <div className="nav-section">Workspace</div>
          <button
            className={`nav-btn ${activeTab === 'dashboard' ? 'active' : ''}`}
            onClick={() => setActiveTab('dashboard')}
          >
            <LayoutDashboard size={16} /> Dashboard
          </button>
          <button
            className={`nav-btn ${activeTab === 'candidates' ? 'active' : ''}`}
            onClick={() => setActiveTab('candidates')}
          >
            <Users size={16} /> Candidates
            {candidates.length > 0 && (
              <span className="nav-badge">{candidates.length}</span>
            )}
          </button>
          <button
            className={`nav-btn ${activeTab === 'banks' ? 'active' : ''}`}
            onClick={() => setActiveTab('banks')}
          >
            <Building2 size={16} /> Partner Banks
          </button>

          <div className="nav-section">Curriculum</div>
          <button
            className={`nav-btn ${activeTab === 'content' ? 'active' : ''}`}
            onClick={() => setActiveTab('content')}
          >
            <BookOpen size={16} /> Training Library
          </button>
          <button
            className={`nav-btn ${activeTab === 'assessment' ? 'active' : ''}`}
            onClick={() => setActiveTab('assessment')}
          >
            <ClipboardList size={16} /> Assessments
          </button>
          <button
            className={`nav-btn ${activeTab === 'mock_videos' ? 'active' : ''}`}
            onClick={() => setActiveTab('mock_videos')}
          >
            <Mic size={16} /> AI Interviews
            {liveSessions.length > 0 ? (
              <span className="nav-badge live">LIVE {liveSessions.length}</span>
            ) : (
              mockRecordings.length > 0 && (
                <span className="nav-badge">{mockRecordings.length}</span>
              )
            )}
          </button>

          <div className="nav-section">Verifications</div>
          <button
            className={`nav-btn ${activeTab === 'grooming' ? 'active' : ''}`}
            onClick={() => setActiveTab('grooming')}
          >
            <UserCheck size={16} /> Grooming
            {pendingGroomingCount > 0 && (
              <span className="nav-badge warn">{pendingGroomingCount}</span>
            )}
          </button>
          <button
            className={`nav-btn ${activeTab === 'nism' ? 'active' : ''}`}
            onClick={() => setActiveTab('nism')}
          >
            <FileCheck2 size={16} /> NISM Exams
            {pendingNismCount > 0 && (
              <span className="nav-badge warn">{pendingNismCount}</span>
            )}
          </button>
        </div>

        <div className="sidebar-footer">
          <button
            className="nav-btn"
            onClick={() => {
              localStorage.removeItem('fic_admin_session');
              setAdminUser(null);
            }}
          >
            <LogOut size={16} /> Sign Out
          </button>
        </div>
      </aside>

      <main className="main">
        <div className="container">
        {activeTab === 'dashboard' && (
          <>
            <div className="topbar">
              <div>
                <h2>Operations Dashboard</h2>
                <p>
                  Monitor candidate readiness across partner banks and pending
                  verification queues.
                </p>
              </div>
              <button
                className="btn btn-primary"
                onClick={() => setActiveTab('candidates')}
              >
                <Plus size={16} /> Onboard Candidate
              </button>
            </div>

            <div className="kpi-grid">
              <div className="card">
                <div className="kpi-label">Total Candidates</div>
                <div className="kpi-value">{candidates.length}</div>
              </div>
              <div className="card">
                <div className="kpi-label">Interview Ready</div>
                <div className="kpi-value" style={{ color: '#0d9488' }}>
                  {interviewReadyCount}
                </div>
              </div>
              <div className="card">
                <div className="kpi-label">Pending Grooming Videos</div>
                <div className="kpi-value" style={{ color: '#d97706' }}>
                  {pendingGroomingCount}
                </div>
              </div>
              <div className="card">
                <div className="kpi-label">Pending NISM Verifications</div>
                <div className="kpi-value" style={{ color: '#d97706' }}>
                  {pendingNismCount}
                </div>
              </div>
            </div>

            <div className="card">
              <div className="card-header">
                <div>
                  <h3 className="card-title">Candidate Pipeline Summary</h3>
                  <p className="card-subtitle">
                    Real-time progress across all partner banking tracks
                  </p>
                </div>
              </div>
              <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Candidate</th>
                    <th>Mobile No (Login ID)</th>
                    <th>Bank Track</th>
                    <th>Completion Progress</th>
                    <th>Overall Score</th>
                    <th>Status</th>
                    <th style={{ textAlign: 'right' }}>Details</th>
                  </tr>
                </thead>
                <tbody>
                  {candidates.map((c) => {
                    const mobileDisplay = formatCandidateMobileLogin(c.loginId, c.phone);
                    const needsPhoneSetup = !/^\d{10}$/.test(mobileDisplay);
                    const prog = computeCandidateCompletion(c, contentItems);
                    return (
                    <tr key={c.id}>
                      <td style={{ fontWeight: 600 }}>{c.fullName}</td>
                      <td>
                        {needsPhoneSetup ? (
                          <button
                            type="button"
                            className="btn btn-outline"
                            style={{
                              padding: '3px 9px',
                              fontSize: 11.5,
                              color: '#1d4ed8',
                              borderColor: '#93c5fd',
                              fontWeight: 700,
                            }}
                            onClick={() => void handleUpdateCandidatePhone(c)}
                          >
                            + Set Mobile No
                          </button>
                        ) : (
                          <span style={{ fontWeight: 600 }}>{mobileDisplay}</span>
                        )}
                      </td>
                      <td>{c.bankName}</td>
                      <td style={{ minWidth: 195 }}>
                        <div
                          style={{
                            display: 'flex',
                            justifyContent: 'space-between',
                            fontSize: 12,
                            fontWeight: 700,
                            marginBottom: 4,
                          }}
                        >
                          <span style={{ color: '#0f172a' }}>{prog.stageLabel}</span>
                          <span style={{ color: '#1d4ed8' }}>{prog.percent}%</span>
                        </div>
                        <div
                          style={{
                            height: 7,
                            borderRadius: 999,
                            background: '#e2e8f0',
                            overflow: 'hidden',
                          }}
                        >
                          <div
                            style={{
                              width: `${prog.percent}%`,
                              height: '100%',
                              borderRadius: 999,
                              background:
                                prog.percent >= 100
                                  ? '#10b981'
                                  : 'linear-gradient(90deg, #1d4ed8, #38bdf8)',
                            }}
                          />
                        </div>
                        <div style={{ fontSize: 11, color: '#64748b', marginTop: 3 }}>
                          Lessons: {prog.doneLessons} / {prog.totalLessons} completed
                        </div>
                      </td>
                      <td>
                        {c.overallScore != null ? `${c.overallScore}%` : '—'}
                      </td>
                      <td>
                        <span
                          className={`pill ${
                            c.readinessStatus === 'INTERVIEW_READY'
                              ? 'pill-ready'
                              : 'pill-progress'
                          }`}
                        >
                          {c.readinessStatus === 'INTERVIEW_READY'
                            ? 'INTERVIEW READY'
                            : 'IN TRAINING'}
                        </span>
                      </td>
                      <td style={{ textAlign: 'right' }}>
                        <button
                          type="button"
                          className="btn btn-outline"
                          style={{
                            padding: '5px 10px',
                            fontSize: 12,
                            fontWeight: 700,
                            color: '#1d4ed8',
                            borderColor: '#bfdbfe',
                          }}
                          disabled={loadingProgressId === c.id}
                          onClick={() => void handleOpenCandidateProgress(c)}
                        >
                          {loadingProgressId === c.id ? 'Loading...' : 'View Progress'}
                        </button>
                      </td>
                    </tr>
                  );
                  })}
                </tbody>
              </table>
              </div>
            </div>
          </>
        )}

        {activeTab === 'candidates' && (
          <>
            <div className="topbar">
              <div>
                <h2>Candidate Onboarding &amp; Directory</h2>
                <p>
                  Select a target bank (e.g. HDFC Bank), enter the candidate&apos;s Mobile Number (used as Login ID) &amp; Password.
                </p>
              </div>
            </div>

            <div className="card" style={{ marginBottom: 20 }}>
              <h3 style={{ fontSize: 16 }}>Create New Candidate</h3>
              <form onSubmit={handleOnboardCandidate}>
                <div className="form-grid">
                  <select
                    className="select"
                    value={newBankId}
                    onChange={(e) => setNewBankId(e.target.value)}
                  >
                    {banks.map((b) => (
                      <option key={b.id} value={b.id}>
                        {b.name} ({b.code})
                      </option>
                    ))}
                  </select>
                  <input
                    className="input"
                    placeholder="Candidate Full Name *"
                    value={newName}
                    onChange={(e) => setNewName(e.target.value)}
                    required
                  />
                  <input
                    className="input"
                    type="tel"
                    placeholder="Mobile Number (Login ID) * e.g. 9876543210"
                    value={newPhone}
                    onChange={(e) => setNewPhone(e.target.value)}
                    required
                  />
                  <input
                    className="input"
                    placeholder="Email Address (Optional)"
                    value={newEmail}
                    onChange={(e) => setNewEmail(e.target.value)}
                  />
                  <input
                    className="input"
                    placeholder="Password (optional — auto-generated if blank)"
                    value={newCustomPassword}
                    onChange={(e) => setNewCustomPassword(e.target.value)}
                  />
                </div>
                <div style={{ marginTop: 14 }}>
                  <button
                    type="submit"
                    className="btn btn-primary"
                    disabled={isOnboarding}
                  >
                    <Plus size={16} />{' '}
                    {isOnboarding
                      ? 'Saving to Live DB...'
                      : 'Create Candidate Account'}
                  </button>
                </div>
              </form>

              {generatedCreds && (
                <div
                  style={{
                    marginTop: 14,
                    padding: '12px 14px',
                    background: '#ccfbf1',
                    color: '#0f766e',
                    borderRadius: 10,
                    fontSize: 13.5,
                    fontWeight: 600,
                  }}
                >
                  {generatedCreds}
                </div>
              )}
            </div>

            <div className="card">
              <div className="card-header">
                <div>
                  <h3 className="card-title">All Candidates ({candidates.length})</h3>
                  <p className="card-subtitle">
                    Search candidates by name, login ID, or bank
                  </p>
                </div>
                <input
                  className="input"
                  style={{ maxWidth: 260 }}
                  placeholder="Search candidates..."
                  value={candSearch}
                  onChange={(e) => setCandSearch(e.target.value)}
                />
              </div>
              <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Name</th>
                    <th>Phone / Login ID</th>
                    <th>Bank</th>
                    <th>Progress</th>
                    <th>Overall</th>
                    <th>Certificate</th>
                    <th style={{ textAlign: 'right' }}>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {candidates
                    .filter((c) => {
                      const q = candSearch.trim().toLowerCase();
                      if (!q) return true;
                      return (
                        c.fullName.toLowerCase().includes(q) ||
                        c.loginId.toLowerCase().includes(q) ||
                        c.phone.toLowerCase().includes(q) ||
                        c.bankName.toLowerCase().includes(q)
                      );
                    })
                    .map((c, idx, filteredList) => (
                    <tr key={c.id}>
                      <td style={{ whiteSpace: 'nowrap' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <span className="cand-avatar">
                            {(c.fullName || 'C').trim().charAt(0).toUpperCase()}
                          </span>
                          <span style={{ fontWeight: 600, color: '#0f172a' }}>
                            {c.fullName}
                          </span>
                        </div>
                      </td>
                      <td style={{ whiteSpace: 'nowrap' }}>
                        {(() => {
                          const mobileDisplay = formatCandidateMobileLogin(
                            c.loginId,
                            c.phone
                          );
                          const isTenDigit = /^\d{10}$/.test(mobileDisplay);
                          return isTenDigit ? (
                            <span
                              style={{
                                fontWeight: 600,
                                fontVariantNumeric: 'tabular-nums',
                                color: '#334155',
                              }}
                            >
                              {mobileDisplay}
                            </span>
                          ) : (
                            <span className="pill pill-rejected">
                              Mobile Not Set
                            </span>
                          );
                        })()}
                      </td>
                      <td style={{ whiteSpace: 'nowrap' }}>
                        <span className="pill pill-neutral">{c.bankName}</span>
                      </td>
                      <td style={{ minWidth: 195 }}>
                        {(() => {
                          const prog = computeCandidateCompletion(
                            c,
                            contentItems
                          );
                          return (
                            <div>
                              <div
                                style={{
                                  display: 'flex',
                                  justifyContent: 'space-between',
                                  fontSize: 11.5,
                                  fontWeight: 700,
                                  marginBottom: 3,
                                }}
                              >
                                <span>{prog.stageLabel}</span>
                                <span style={{ color: '#1d4ed8' }}>
                                  {prog.percent}%
                                </span>
                              </div>
                              <div
                                style={{
                                  height: 6,
                                  borderRadius: 999,
                                  background: '#e2e8f0',
                                  overflow: 'hidden',
                                }}
                              >
                                <div
                                  style={{
                                    width: `${prog.percent}%`,
                                    height: '100%',
                                    borderRadius: 999,
                                    background:
                                      prog.percent >= 100
                                        ? '#10b981'
                                        : '#2563eb',
                                  }}
                                />
                              </div>
                              <div
                                style={{
                                  fontSize: 11,
                                  color: '#64748b',
                                  marginTop: 2,
                                }}
                              >
                                {prog.doneLessons}/{prog.totalLessons} Lessons Done
                              </div>
                            </div>
                          );
                        })()}
                      </td>
                      <td style={{ whiteSpace: 'nowrap', fontWeight: 600, color: '#334155' }}>
                        {c.overallScore != null ? `${c.overallScore}%` : '—'}
                      </td>
                      <td style={{ whiteSpace: 'nowrap' }}>
                        {c.certificateCode ? (
                          <span className="pill pill-ready">
                            <Award
                              size={12}
                              style={{ verticalAlign: 'middle', marginRight: 4 }}
                            />
                            {c.certificateCode}
                          </span>
                        ) : (
                          <span className="pill pill-neutral">Pending</span>
                        )}
                      </td>
                      <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>
                        <div className="action-menu-wrap">
                          <button
                            type="button"
                            className="btn btn-outline"
                            style={{
                              padding: '5px 11px',
                              fontSize: 12,
                              fontWeight: 700,
                              color: '#047857',
                              background: '#ecfdf5',
                              borderColor: '#a7f3d0',
                            }}
                            disabled={loadingProgressId === c.id}
                            onClick={() => {
                              setOpenCandidateMenuId(null);
                              void handleOpenCandidateProgress(c);
                            }}
                          >
                            {loadingProgressId === c.id ? '...' : 'View Progress'}
                          </button>
                          <button
                            type="button"
                            className="action-kebab-btn"
                            title="More actions"
                            onClick={() =>
                              setOpenCandidateMenuId((prev) =>
                                prev === c.id ? null : c.id
                              )
                            }
                          >
                            <MoreVertical size={15} />
                          </button>
                          {openCandidateMenuId === c.id && (
                            <div
                              className={`action-dropdown ${
                                filteredList.length > 1 && idx >= filteredList.length - 2
                                  ? 'open-up'
                                  : ''
                              }`}
                            >
                              <button
                                type="button"
                                className="action-dropdown-item"
                                onClick={() => {
                                  setOpenCandidateMenuId(null);
                                  void handleUpdateCandidatePhone(c);
                                }}
                              >
                                <Smartphone size={14} color="#1d4ed8" />
                                {/^\d{10}$/.test(c.loginId)
                                  ? 'Change Mobile'
                                  : 'Set Mobile'}
                              </button>
                              <button
                                type="button"
                                className="action-dropdown-item"
                                onClick={() => {
                                  setOpenCandidateMenuId(null);
                                  void handleResetCandidatePassword(c.loginId);
                                }}
                              >
                                <KeyRound size={14} color="#475569" />
                                Reset Password
                              </button>
                            </div>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              </div>
            </div>
          </>
        )}

        {activeTab === 'banks' && (
          <>
            <div className="topbar">
              <div>
                <h2>Partner Banks &amp; Training Tracks</h2>
                <p>Configure bank-specific preparation and recruitment programs.</p>
              </div>
            </div>

            <div className="card" style={{ marginBottom: 20 }}>
              <h3 style={{ fontSize: 16 }}>Add Partner Bank</h3>
              <form onSubmit={handleAddBank}>
                <div className="form-grid">
                  <input
                    className="input"
                    placeholder="Bank Name (e.g. Kotak Mahindra Bank)"
                    value={bankName}
                    onChange={(e) => setBankName(e.target.value)}
                    required
                  />
                  <input
                    className="input"
                    placeholder="Short Code (e.g. KOTAK)"
                    value={bankCode}
                    onChange={(e) => setBankCode(e.target.value)}
                    required
                  />
                  <input
                    className="input"
                    placeholder="Role Title (e.g. Relationship Manager)"
                    value={bankRole}
                    onChange={(e) => setBankRole(e.target.value)}
                  />
                </div>
                <div style={{ marginTop: 14 }}>
                  <button type="submit" className="btn btn-primary">
                    <Plus size={16} /> Add Bank Track
                  </button>
                </div>
              </form>
            </div>

            <div className="kpi-grid">
              {banks.map((b) => (
                <div className="card stack" key={b.id}>
                  <div className="row" style={{ justifyContent: 'space-between' }}>
                    <strong>{b.name}</strong>
                    <span className="pill pill-progress">{b.code}</span>
                  </div>
                  <div style={{ fontSize: 13, fontWeight: 600, color: '#134074' }}>
                    {b.roleTitle}
                  </div>
                  <p style={{ fontSize: 12.5, color: '#475569' }}>
                    {b.description}
                  </p>
                </div>
              ))}
            </div>
          </>
        )}

        {activeTab === 'content' && (
          <>
            <div className="topbar">
              <div>
                <h2>Training Content Library</h2>
                <p>
                  Manage Day-wise video lectures, PDF study guides, and lesson check
                  quizzes published to the Candidate App.
                </p>
              </div>
              <button
                type="button"
                className="btn btn-primary"
                onClick={() => {
                  setUploadStatus(null);
                  setShowUploadModal(true);
                }}
              >
                <Plus size={16} /> Upload New Lesson
              </button>
            </div>

            {uploadStatus && (
              <div
                className="card"
                style={{
                  marginBottom: 16,
                  padding: '12px 16px',
                  background: '#ecfdf5',
                  borderColor: '#6ee7b7',
                  color: '#065f46',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 10,
                }}
              >
                <div className="row" style={{ gap: 8 }}>
                  <CheckCircle2 size={17} />
                  <span style={{ fontSize: 13, fontWeight: 600 }}>{uploadStatus}</span>
                </div>
                <button
                  type="button"
                  className="btn"
                  style={{ padding: 4, background: 'transparent', color: '#065f46' }}
                  onClick={() => setUploadStatus(null)}
                >
                  <X size={15} />
                </button>
              </div>
            )}

            {editingModuleId && (
              <div
                id="edit-lesson-panel"
                className="card"
                style={{
                  marginBottom: 18,
                  border: '2px solid #059669',
                  background: '#f0fdf4',
                }}
              >
                <div className="row" style={{ justifyContent: 'space-between', marginBottom: 4 }}>
                  <h3 style={{ fontSize: 15.5, margin: 0, color: '#064e3b' }}>
                    Edit Lesson Details &amp; Media Files
                  </h3>
                  <button
                    type="button"
                    className="btn"
                    style={{ padding: 4, background: 'transparent' }}
                    onClick={() => setEditingModuleId(null)}
                  >
                    <X size={16} />
                  </button>
                </div>
                <p style={{ fontSize: 12, color: '#475569', marginBottom: 12 }}>
                  Update Lesson Title, Day Number, Day Name, or attach/replace Video &amp; PDF files without losing your quiz questions.
                </p>
                <form onSubmit={handleSaveEditModule}>
                  <div className="mcq-options-grid">
                    <div>
                      <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 4 }}>
                        Target Section
                      </label>
                      <select
                        className="select"
                        value={editModCategory}
                        onChange={(e) =>
                          setEditModCategory(
                            e.target.value as
                              | 'BANK_PREP'
                              | 'SELF_INTRO_GUIDE'
                              | 'GROOMING_GUIDE'
                              | 'NISM_MATERIAL'
                          )
                        }
                      >
                        <option value="BANK_PREP">Bank Preparation Course (Day-wise)</option>
                        <option value="SELF_INTRO_GUIDE">Self Introduction Guide</option>
                        <option value="GROOMING_GUIDE">Grooming &amp; Dress Code Guide</option>
                        <option value="NISM_MATERIAL">NISM Study Material</option>
                      </select>
                    </div>
                    <div>
                      <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 4 }}>
                        Lesson Title *
                      </label>
                      <input
                        className="input"
                        value={editModTitle}
                        onChange={(e) => setEditModTitle(e.target.value)}
                        required
                      />
                    </div>
                    {editModCategory === 'BANK_PREP' && (
                      <>
                        <div>
                          <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 4 }}>
                            Training Day No. *
                          </label>
                          <input
                            type="number"
                            min={1}
                            className="input"
                            value={editModDay}
                            onChange={(e) => setEditModDay(e.target.value)}
                            required
                          />
                        </div>
                        <div>
                          <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 4 }}>
                            Day Name / Topic
                          </label>
                          <input
                            className="input"
                            placeholder="e.g. HDFC Introduction"
                            value={editModDayTitle}
                            onChange={(e) => setEditModDayTitle(e.target.value)}
                          />
                        </div>
                      </>
                    )}
                  </div>

                  <div className="mcq-options-grid" style={{ marginTop: 12 }}>
                    <label
                      className="btn btn-outline"
                      style={{
                        cursor: 'pointer',
                        background: '#ffffff',
                        justifyContent: 'flex-start',
                        padding: '10px 12px',
                      }}
                    >
                      <Video size={16} color="#1d4ed8" />{' '}
                      {editVideoFile
                        ? `Video: ${editVideoFile.name}`
                        : 'Attach / Replace Video (.mp4)'}
                      <input
                        type="file"
                        accept="video/mp4,video/webm"
                        style={{ display: 'none' }}
                        onChange={(e) =>
                          setEditVideoFile(e.target.files?.[0] ?? null)
                        }
                      />
                    </label>
                    <label
                      className="btn btn-outline"
                      style={{
                        cursor: 'pointer',
                        background: '#ffffff',
                        justifyContent: 'flex-start',
                        padding: '10px 12px',
                      }}
                    >
                      <BookOpen size={16} color="#059669" />{' '}
                      {editPdfFile
                        ? `PDF: ${editPdfFile.name}`
                        : 'Attach / Replace PDF (.pdf)'}
                      <input
                        type="file"
                        accept="application/pdf,.pdf"
                        style={{ display: 'none' }}
                        onChange={(e) =>
                          setEditPdfFile(e.target.files?.[0] ?? null)
                        }
                      />
                    </label>
                  </div>

                  <div className="row" style={{ marginTop: 14, gap: 10 }}>
                    <button
                      type="submit"
                      className="btn btn-primary"
                      disabled={savingEditModule}
                    >
                      {savingEditModule ? 'Saving Changes...' : 'Save Lesson Changes'}
                    </button>
                    <button
                      type="button"
                      className="btn btn-outline"
                      style={{ background: '#ffffff' }}
                      onClick={() => setEditingModuleId(null)}
                    >
                      Cancel
                    </button>
                  </div>
                </form>
              </div>
            )}

            {editingDemoId && (
              <div
                id="edit-demo-panel"
                className="card"
                style={{
                  marginBottom: 18,
                  border: '2px solid #2563eb',
                  background: '#eff6ff',
                }}
              >
                <div className="row" style={{ justifyContent: 'space-between', marginBottom: 4 }}>
                  <h3 style={{ fontSize: 15.5, margin: 0 }}>
                    Edit Lesson Check Questions ({editDemoQuestions.length})
                  </h3>
                  <button
                    type="button"
                    className="btn"
                    style={{ padding: 4, background: 'transparent' }}
                    onClick={() => setEditingDemoId(null)}
                  >
                    <X size={16} />
                  </button>
                </div>
                <p style={{ fontSize: 12, color: '#475569', marginBottom: 12 }}>
                  Candidates must answer all questions below correctly to unlock the next lesson.
                </p>
                <form onSubmit={handleSaveDemoQuestion}>
                  {editDemoQuestions.map((qItem, qIdx) => (
                    <div
                      key={qIdx}
                      style={{
                        padding: 14,
                        borderRadius: 10,
                        background: '#ffffff',
                        border: '1px solid #bfdbfe',
                        marginBottom: 12,
                      }}
                    >
                      <div className="row" style={{ justifyContent: 'space-between', marginBottom: 8 }}>
                        <span style={{ fontSize: 12, fontWeight: 800, color: '#1d4ed8' }}>
                          Question #{qIdx + 1}
                        </span>
                        <div className="row" style={{ gap: 8 }}>
                          <select
                            className="select"
                            style={{ width: 150, padding: '4px 8px', fontSize: 12 }}
                            value={String(qItem.correctIndex)}
                            onChange={(e) => {
                              const val = Number(e.target.value) || 0;
                              setEditDemoQuestions((prev) =>
                                prev.map((it, idx) =>
                                  idx === qIdx ? { ...it, correctIndex: val } : it
                                )
                              );
                            }}
                          >
                            <option value="0">Answer: Option A</option>
                            <option value="1">Answer: Option B</option>
                            <option value="2">Answer: Option C</option>
                            <option value="3">Answer: Option D</option>
                          </select>
                          <button
                            type="button"
                            className="btn-icon-danger"
                            onClick={() =>
                              setEditDemoQuestions((prev) =>
                                prev.length === 1
                                  ? [{ ...EMPTY_DEMO_QUESTION }]
                                  : prev.filter((_, idx) => idx !== qIdx)
                              )
                            }
                          >
                            <Trash2 size={13} />
                          </button>
                        </div>
                      </div>
                      <input
                        className="input"
                        style={{ width: '100%', marginBottom: 10 }}
                        placeholder={`Question #${qIdx + 1} *`}
                        value={qItem.question}
                        onChange={(e) => {
                          const val = e.target.value;
                          setEditDemoQuestions((prev) =>
                            prev.map((it, idx) =>
                              idx === qIdx ? { ...it, question: val } : it
                            )
                          );
                        }}
                      />
                      <div className="mcq-options-grid">
                        <input
                          className="input"
                          placeholder="Option A *"
                          value={qItem.optionA}
                          onChange={(e) => {
                            const val = e.target.value;
                            setEditDemoQuestions((prev) =>
                              prev.map((it, idx) =>
                                idx === qIdx ? { ...it, optionA: val } : it
                              )
                            );
                          }}
                        />
                        <input
                          className="input"
                          placeholder="Option B *"
                          value={qItem.optionB}
                          onChange={(e) => {
                            const val = e.target.value;
                            setEditDemoQuestions((prev) =>
                              prev.map((it, idx) =>
                                idx === qIdx ? { ...it, optionB: val } : it
                              )
                            );
                          }}
                        />
                        <input
                          className="input"
                          placeholder="Option C (Optional)"
                          value={qItem.optionC}
                          onChange={(e) => {
                            const val = e.target.value;
                            setEditDemoQuestions((prev) =>
                              prev.map((it, idx) =>
                                idx === qIdx ? { ...it, optionC: val } : it
                              )
                            );
                          }}
                        />
                        <input
                          className="input"
                          placeholder="Option D (Optional)"
                          value={qItem.optionD}
                          onChange={(e) => {
                            const val = e.target.value;
                            setEditDemoQuestions((prev) =>
                              prev.map((it, idx) =>
                                idx === qIdx ? { ...it, optionD: val } : it
                              )
                            );
                          }}
                        />
                      </div>
                    </div>
                  ))}
                  <div className="row" style={{ marginTop: 12, gap: 10 }}>
                    <button
                      type="button"
                      className="btn btn-outline"
                      style={{
                        background: '#ffffff',
                        color: '#1d4ed8',
                        borderColor: '#93c5fd',
                        fontWeight: 700,
                      }}
                      onClick={() =>
                        setEditDemoQuestions((prev) => [
                          ...prev,
                          { ...EMPTY_DEMO_QUESTION },
                        ])
                      }
                    >
                      <Plus size={15} /> Add Question #{editDemoQuestions.length + 1}
                    </button>
                    <button
                      type="submit"
                      className="btn btn-primary"
                      disabled={savingDemoQ}
                    >
                      {savingDemoQ ? 'Saving...' : 'Save All Demo Questions'}
                    </button>
                    <button
                      type="button"
                      className="btn btn-outline"
                      style={{ background: '#ffffff' }}
                      onClick={() => setEditingDemoId(null)}
                    >
                      Cancel
                    </button>
                  </div>
                </form>
              </div>
            )}

            {/* Published Content Library Table — Primary Scannable Workspace */}
            <div className="card">
              <div className="card-header" style={{ flexWrap: 'wrap', gap: 12 }}>
                <div>
                  <h3 className="card-title">
                    Published Lessons &amp; Materials ({contentItems.length})
                  </h3>
                  <p className="card-subtitle">
                    Filter by bank or section, click Edit to modify, or use ⋮ for PDF/thumbnail/delete actions
                  </p>
                </div>
                <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
                  <select
                    className="select"
                    style={{ width: 150 }}
                    value={contentBankFilter}
                    onChange={(e) => setContentBankFilter(e.target.value)}
                  >
                    <option value="ALL">All Banks</option>
                    {banks.map((b) => (
                      <option key={b.id} value={b.name}>
                        {b.name}
                      </option>
                    ))}
                  </select>
                  <select
                    className="select"
                    style={{ width: 170 }}
                    value={contentCatFilter}
                    onChange={(e) => setContentCatFilter(e.target.value)}
                  >
                    <option value="ALL">All Sections</option>
                    <option value="BANK_PREP">Bank Preparation</option>
                    <option value="SELF_INTRO_GUIDE">Self Intro Guide</option>
                    <option value="GROOMING_GUIDE">Grooming Guide</option>
                    <option value="NISM_MATERIAL">NISM Material</option>
                  </select>
                  <div style={{ position: 'relative' }}>
                    <Search
                      size={14}
                      style={{ position: 'absolute', left: 10, top: 11, color: '#64748b' }}
                    />
                    <input
                      className="input"
                      style={{ paddingLeft: 30, width: 210 }}
                      placeholder="Search lessons..."
                      value={contentSearch}
                      onChange={(e) => setContentSearch(e.target.value)}
                    />
                  </div>
                </div>
              </div>
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Lesson</th>
                      <th style={{ width: 130 }}>Format</th>
                      <th style={{ width: 120 }}>Quiz</th>
                      <th style={{ width: 160, textAlign: 'right' }}>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {contentItems
                      .filter((item) => {
                        if (contentBankFilter !== 'ALL' && item.bankName !== contentBankFilter) {
                          return false;
                        }
                        if (contentCatFilter !== 'ALL' && item.category !== contentCatFilter) {
                          return false;
                        }
                        const s = contentSearch.trim().toLowerCase();
                        if (!s) return true;
                        return (
                          item.title.toLowerCase().includes(s) ||
                          (item.dayTitle ?? '').toLowerCase().includes(s) ||
                          item.bankName.toLowerCase().includes(s)
                        );
                      })
                      .map((item, idx, filteredArr) => {
                        const qCount =
                          item.demoQuestions?.length ?? (item.demoQuestion ? 1 : 0);
                        const sectionMeta =
                          item.category === 'BANK_PREP'
                            ? item.dayTitle
                              ? `Day ${item.dayNumber} • ${item.dayTitle}`
                              : `Day ${item.dayNumber}`
                            : item.category === 'SELF_INTRO_GUIDE'
                            ? 'Self Intro Guide'
                            : item.category === 'GROOMING_GUIDE'
                            ? 'Grooming Guide'
                            : 'NISM Material';

                        return (
                          <tr key={item.id}>
                            <td>
                              <div className="row" style={{ gap: 12, flexWrap: 'nowrap' }}>
                                {item.contentType === 'VIDEO' && item.thumbnailUrl ? (
                                  <img
                                    src={item.thumbnailUrl}
                                    alt={item.title}
                                    style={{
                                      width: 72,
                                      height: 42,
                                      objectFit: 'cover',
                                      borderRadius: 8,
                                      border: '1px solid #cbd5e1',
                                      flexShrink: 0,
                                    }}
                                  />
                                ) : (
                                  <div
                                    style={{
                                      width: 72,
                                      height: 42,
                                      borderRadius: 8,
                                      background:
                                        item.contentType === 'VIDEO'
                                          ? 'linear-gradient(135deg, #0f172a, #1d4ed8)'
                                          : '#ecfdf5',
                                      border: '1px solid #e2e8f0',
                                      display: 'flex',
                                      alignItems: 'center',
                                      justifyContent: 'center',
                                      flexShrink: 0,
                                    }}
                                  >
                                    {item.contentType === 'VIDEO' ? (
                                      <Video size={18} color="#93c5fd" />
                                    ) : (
                                      <FileText size={18} color="#059669" />
                                    )}
                                  </div>
                                )}
                                <div style={{ minWidth: 0 }}>
                                  <div style={{ fontWeight: 700, color: '#0f172a', fontSize: 13.5 }}>
                                    {item.title}
                                  </div>
                                  <div style={{ fontSize: 12, color: '#64748b', marginTop: 2 }}>
                                    {item.bankName} • {sectionMeta}
                                  </div>
                                </div>
                              </div>
                            </td>
                            <td style={{ whiteSpace: 'nowrap' }}>
                              <div className="row" style={{ gap: 5, flexWrap: 'nowrap' }}>
                                {item.contentType === 'VIDEO' && (
                                  <span className="pill pill-progress">VIDEO</span>
                                )}
                                {(item.contentType === 'PDF' || item.pdfUrl) && (
                                  <span className="pill pill-ready">PDF</span>
                                )}
                              </div>
                            </td>
                            <td style={{ whiteSpace: 'nowrap' }}>
                              {item.category === 'BANK_PREP' ? (
                                <button
                                  type="button"
                                  className={`pill ${qCount > 0 ? 'pill-ready' : 'pill-pending'}`}
                                  style={{ border: 'none', cursor: 'pointer' }}
                                  onClick={() => {
                                    setOpenContentMenuId(null);
                                    startEditDemoQuestion(item);
                                  }}
                                >
                                  {qCount > 0 ? `${qCount} Q Ready` : '+ Add Quiz'}
                                </button>
                              ) : (
                                <span style={{ color: '#94a3b8' }}>—</span>
                              )}
                            </td>
                            <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>
                              <div className="action-menu-wrap">
                                <button
                                  type="button"
                                  className="btn btn-outline"
                                  style={{
                                    padding: '5px 11px',
                                    fontSize: 12,
                                    fontWeight: 700,
                                    color: '#1d4ed8',
                                    background: '#eff6ff',
                                    borderColor: '#bfdbfe',
                                  }}
                                  onClick={() => {
                                    setOpenContentMenuId(null);
                                    startEditModule(item);
                                  }}
                                >
                                  <Pencil size={13} /> Edit
                                </button>
                                <button
                                  type="button"
                                  className="action-kebab-btn"
                                  title="Lesson actions"
                                  onClick={() =>
                                    setOpenContentMenuId((prev) =>
                                      prev === item.id ? null : item.id
                                    )
                                  }
                                >
                                  <MoreVertical size={15} />
                                </button>
                                {openContentMenuId === item.id && (
                                  <div
                                    className={`action-dropdown ${
                                      filteredArr.length > 1 && idx >= filteredArr.length - 2
                                        ? 'open-up'
                                        : ''
                                    }`}
                                    style={{ minWidth: 192 }}
                                  >
                                    {item.category === 'BANK_PREP' && (
                                      <button
                                        type="button"
                                        className="action-dropdown-item"
                                        onClick={() => {
                                          setOpenContentMenuId(null);
                                          startEditDemoQuestion(item);
                                        }}
                                      >
                                        <ClipboardList size={14} color="#1d4ed8" />
                                        {qCount > 0
                                          ? `Edit Questions (${qCount})`
                                          : 'Add Lesson Quiz'}
                                      </button>
                                    )}
                                    {item.contentType === 'VIDEO' && (
                                      <label className="action-dropdown-item">
                                        <Image size={14} color="#475569" />
                                        {item.thumbnailUrl ? 'Change Thumbnail' : 'Upload Thumbnail'}
                                        <input
                                          type="file"
                                          accept="image/jpeg,image/png,image/webp"
                                          style={{ display: 'none' }}
                                          onChange={(e) => {
                                            setOpenContentMenuId(null);
                                            void handleUploadExistingThumbnail(
                                              item.id,
                                              e.target.files?.[0] ?? null
                                            );
                                          }}
                                        />
                                      </label>
                                    )}
                                    <label className="action-dropdown-item">
                                      <BookOpen size={14} color="#059669" />
                                      {item.pdfUrl ? 'Replace PDF Notes' : 'Attach PDF Notes'}
                                      <input
                                        type="file"
                                        accept="application/pdf,.pdf"
                                        style={{ display: 'none' }}
                                        onChange={(e) => {
                                          setOpenContentMenuId(null);
                                          void handleUploadExistingPdf(
                                            item.id,
                                            e.target.files?.[0] ?? null
                                          );
                                        }}
                                      />
                                    </label>
                                    {item.pdfUrl && item.contentType === 'VIDEO' && (
                                      <a
                                        href={item.pdfUrl}
                                        target="_blank"
                                        rel="noreferrer"
                                        className="action-dropdown-item"
                                        style={{ textDecoration: 'none' }}
                                        onClick={() => setOpenContentMenuId(null)}
                                      >
                                        <ExternalLink size={14} color="#059669" />
                                        Open Lesson PDF
                                      </a>
                                    )}
                                    <a
                                      href={item.mediaUrl}
                                      target="_blank"
                                      rel="noreferrer"
                                      className="action-dropdown-item"
                                      style={{ textDecoration: 'none' }}
                                      onClick={() => setOpenContentMenuId(null)}
                                    >
                                      <ExternalLink size={14} color="#475569" />
                                      Preview Media
                                    </a>
                                    <button
                                      type="button"
                                      className="action-dropdown-item"
                                      style={{ color: '#dc2626' }}
                                      onClick={() => {
                                        setOpenContentMenuId(null);
                                        void handleDeleteContent(item.id);
                                      }}
                                    >
                                      <Trash2 size={14} color="#dc2626" />
                                      Delete Lesson
                                    </button>
                                  </div>
                                )}
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                  </tbody>
                </table>
              </div>
            </div>

            {/* Clean Enterprise Modal for Uploading New Lesson */}
            {showUploadModal && (
              <div className="modal-backdrop">
                <div className="modal-dialog">
                  <div className="modal-dialog-header">
                    <div>
                      <h3 style={{ margin: 0, fontSize: 16.5, color: '#091e3a' }}>
                        Upload New Training Lesson
                      </h3>
                      <p style={{ margin: '2px 0 0', fontSize: 12.5, color: '#64748b' }}>
                        Add a Video lecture, PDF notes, thumbnail, and optional check quiz.
                      </p>
                    </div>
                    <button
                      type="button"
                      className="btn"
                      style={{ padding: 6, background: '#e2e8f0', color: '#0f172a' }}
                      onClick={() => setShowUploadModal(false)}
                    >
                      <X size={16} />
                    </button>
                  </div>

                  <div className="modal-dialog-body">
                    <form onSubmit={handleAddContent}>
                      <div className="mcq-options-grid">
                        <div>
                          <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 5 }}>
                            Partner Bank
                          </label>
                          <select
                            className="select"
                            value={modBankId}
                            onChange={(e) => setModBankId(e.target.value)}
                          >
                            {banks.map((b) => (
                              <option key={b.id} value={b.id}>
                                {b.name}
                              </option>
                            ))}
                          </select>
                        </div>
                        <div>
                          <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 5 }}>
                            Target Section
                          </label>
                          <select
                            className="select"
                            value={modCategory}
                            onChange={(e) =>
                              setModCategory(
                                e.target.value as
                                  | 'BANK_PREP'
                                  | 'SELF_INTRO_GUIDE'
                                  | 'GROOMING_GUIDE'
                                  | 'NISM_MATERIAL'
                              )
                            }
                          >
                            <option value="BANK_PREP">Bank Preparation Course (Day-wise)</option>
                            <option value="SELF_INTRO_GUIDE">Self Introduction Guide</option>
                            <option value="GROOMING_GUIDE">Grooming &amp; Dress Code Guide</option>
                            <option value="NISM_MATERIAL">NISM Study Material</option>
                          </select>
                        </div>
                      </div>

                      <div style={{ marginTop: 12 }}>
                        <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 5 }}>
                          Lesson Title *
                        </label>
                        <input
                          className="input"
                          placeholder="e.g. HDFC Savings Accounts & KYC Compliance"
                          value={modTitle}
                          onChange={(e) => setModTitle(e.target.value)}
                          required
                        />
                      </div>

                      {modCategory === 'BANK_PREP' && (
                        <div className="mcq-options-grid" style={{ marginTop: 12 }}>
                          <div>
                            <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 5 }}>
                              Training Day No. *
                            </label>
                            <input
                              type="number"
                              min={1}
                              step={1}
                              className="input"
                              placeholder="e.g. 1, 2, 3..."
                              value={modDay}
                              onChange={(e) => {
                                const val = e.target.value;
                                setModDay(val);
                                const num = Number(val);
                                const selectedBank = banks.find((b) => b.id === modBankId);
                                if (num >= 1 && selectedBank) {
                                  const existing = contentItems.find(
                                    (c) =>
                                      c.category === 'BANK_PREP' &&
                                      c.bankName === selectedBank.name &&
                                      c.dayNumber === num &&
                                      c.dayTitle
                                  );
                                  if (existing?.dayTitle) {
                                    setModDayTitle(existing.dayTitle);
                                  }
                                }
                              }}
                              required
                            />
                          </div>
                          <div>
                            <label style={{ display: 'block', fontSize: 12, fontWeight: 600, marginBottom: 5 }}>
                              Day Topic Name (Optional)
                            </label>
                            <input
                              className="input"
                              placeholder="e.g. Banking Basics / Sales & Insurance"
                              value={modDayTitle}
                              onChange={(e) => setModDayTitle(e.target.value)}
                            />
                          </div>
                        </div>
                      )}

                      <div className="mcq-options-grid" style={{ marginTop: 14 }}>
                        <label
                          style={{
                            display: 'flex',
                            alignItems: 'center',
                            gap: 12,
                            padding: '14px 16px',
                            borderRadius: 12,
                            border: selectedFile
                              ? '2px solid #2563eb'
                              : '2px dashed #94a3b8',
                            background: selectedFile ? '#eff6ff' : '#f8fafc',
                            cursor: 'pointer',
                          }}
                        >
                          <Video size={22} color="#1d4ed8" />
                          <div style={{ flex: 1, minWidth: 0 }}>
                            <div style={{ fontWeight: 700, fontSize: 13, color: '#0f172a' }}>
                              {selectedFile
                                ? `Video: ${selectedFile.name}`
                                : 'Upload Lesson Video (.mp4)'}
                            </div>
                            <div style={{ fontSize: 11.5, color: '#64748b' }}>
                              MP4 / WebM up to 150 MB (Optional if PDF-only)
                            </div>
                          </div>
                          <input
                            type="file"
                            accept="video/mp4,video/webm"
                            style={{ display: 'none' }}
                            onChange={(e) =>
                              void handleSelectModuleFile(e.target.files?.[0] ?? null)
                            }
                          />
                        </label>

                        <label
                          style={{
                            display: 'flex',
                            alignItems: 'center',
                            gap: 12,
                            padding: '14px 16px',
                            borderRadius: 12,
                            border: selectedPdfFile
                              ? '2px solid #059669'
                              : '2px dashed #94a3b8',
                            background: selectedPdfFile ? '#ecfdf5' : '#f8fafc',
                            cursor: 'pointer',
                          }}
                        >
                          <BookOpen size={22} color="#059669" />
                          <div style={{ flex: 1, minWidth: 0 }}>
                            <div style={{ fontWeight: 700, fontSize: 13, color: '#0f172a' }}>
                              {selectedPdfFile
                                ? `PDF: ${selectedPdfFile.name}`
                                : 'Upload PDF Study Notes (.pdf)'}
                            </div>
                            <div style={{ fontSize: 11.5, color: '#64748b' }}>
                              Attach lesson PDF notes (up to 50 MB)
                            </div>
                          </div>
                          <input
                            type="file"
                            accept="application/pdf,.pdf"
                            style={{ display: 'none' }}
                            onChange={(e) =>
                              setSelectedPdfFile(e.target.files?.[0] ?? null)
                            }
                          />
                        </label>
                      </div>

                      {(selectedFile || modType === 'VIDEO') && (
                        <div
                          style={{
                            marginTop: 12,
                            padding: 12,
                            borderRadius: 10,
                            border: '1px solid #e2e8f0',
                            background: '#f8fafc',
                            display: 'flex',
                            alignItems: 'center',
                            gap: 14,
                            flexWrap: 'wrap',
                          }}
                        >
                          <div
                            style={{
                              width: 112,
                              height: 64,
                              borderRadius: 8,
                              overflow: 'hidden',
                              background: 'linear-gradient(135deg, #0f172a, #1d4ed8)',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              color: '#ffffff',
                              fontSize: 10.5,
                              fontWeight: 600,
                              textAlign: 'center',
                              flexShrink: 0,
                            }}
                          >
                            {thumbPreviewUrl ? (
                              <img
                                src={thumbPreviewUrl}
                                alt="Video thumbnail preview"
                                style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                              />
                            ) : (
                              <span>Auto Frame</span>
                            )}
                          </div>
                          <div style={{ flex: 1, minWidth: 200 }}>
                            <div style={{ fontWeight: 700, fontSize: 13, color: '#0f172a' }}>
                              Video Cover Thumbnail
                            </div>
                            <div style={{ fontSize: 11.5, color: '#64748b', marginBottom: 6 }}>
                              {customThumbFile
                                ? `Custom: ${customThumbFile.name}`
                                : 'Auto-captured from video or choose custom cover.'}
                            </div>
                            <div className="row" style={{ gap: 8 }}>
                              <label
                                className="btn btn-outline"
                                style={{ cursor: 'pointer', padding: '5px 10px', fontSize: 12 }}
                              >
                                Choose Cover Image
                                <input
                                  type="file"
                                  accept="image/jpeg,image/png,image/webp"
                                  style={{ display: 'none' }}
                                  onChange={(e) =>
                                    handleSelectCustomThumbnail(e.target.files?.[0] ?? null)
                                  }
                                />
                              </label>
                              {customThumbFile && (
                                <button
                                  type="button"
                                  className="btn btn-outline"
                                  style={{ padding: '5px 10px', fontSize: 12 }}
                                  onClick={() => handleSelectCustomThumbnail(null)}
                                >
                                  Reset Auto
                                </button>
                              )}
                            </div>
                          </div>
                        </div>
                      )}

                      {modCategory === 'BANK_PREP' && (
                        <div
                          style={{
                            marginTop: 14,
                            padding: 14,
                            borderRadius: 12,
                            border: '1px solid #cbd5e1',
                            background: '#f8fafc',
                          }}
                        >
                          <div style={{ fontWeight: 700, fontSize: 13, color: '#0f172a', marginBottom: 4 }}>
                            Lesson Check Quiz ({modDemoQuestions.length})
                          </div>
                          <div style={{ fontSize: 12, color: '#64748b', marginBottom: 10 }}>
                            Candidates answer these questions after watching the video.
                          </div>

                          {modDemoQuestions.map((qItem, qIdx) => (
                            <div
                              key={qIdx}
                              style={{
                                padding: 12,
                                borderRadius: 10,
                                background: '#ffffff',
                                border: '1px solid #e2e8f0',
                                marginBottom: qIdx < modDemoQuestions.length - 1 ? 10 : 0,
                              }}
                            >
                              <div className="row" style={{ justifyContent: 'space-between', marginBottom: 8 }}>
                                <span style={{ fontSize: 12, fontWeight: 800, color: '#1d4ed8' }}>
                                  Question #{qIdx + 1}
                                </span>
                                <div className="row" style={{ gap: 8 }}>
                                  <select
                                    className="select"
                                    style={{ width: 150, padding: '4px 8px', fontSize: 12 }}
                                    value={String(qItem.correctIndex)}
                                    onChange={(e) => {
                                      const val = Number(e.target.value) || 0;
                                      setModDemoQuestions((prev) =>
                                        prev.map((it, idx) =>
                                          idx === qIdx ? { ...it, correctIndex: val } : it
                                        )
                                      );
                                    }}
                                  >
                                    <option value="0">Answer: Option A</option>
                                    <option value="1">Answer: Option B</option>
                                    <option value="2">Answer: Option C</option>
                                    <option value="3">Answer: Option D</option>
                                  </select>
                                  {modDemoQuestions.length > 1 && (
                                    <button
                                      type="button"
                                      className="btn-icon-danger"
                                      onClick={() =>
                                        setModDemoQuestions((prev) =>
                                          prev.filter((_, idx) => idx !== qIdx)
                                        )
                                      }
                                    >
                                      <Trash2 size={13} />
                                    </button>
                                  )}
                                </div>
                              </div>
                              <input
                                className="input"
                                style={{ width: '100%', marginBottom: 8 }}
                                placeholder={`Question ${qIdx + 1} (e.g. Full form of KYC?)`}
                                value={qItem.question}
                                onChange={(e) => {
                                  const val = e.target.value;
                                  setModDemoQuestions((prev) =>
                                    prev.map((it, idx) =>
                                      idx === qIdx ? { ...it, question: val } : it
                                    )
                                  );
                                }}
                              />
                              <div className="mcq-options-grid">
                                <input
                                  className="input"
                                  placeholder="Option A *"
                                  value={qItem.optionA}
                                  onChange={(e) => {
                                    const val = e.target.value;
                                    setModDemoQuestions((prev) =>
                                      prev.map((it, idx) =>
                                        idx === qIdx ? { ...it, optionA: val } : it
                                      )
                                    );
                                  }}
                                />
                                <input
                                  className="input"
                                  placeholder="Option B *"
                                  value={qItem.optionB}
                                  onChange={(e) => {
                                    const val = e.target.value;
                                    setModDemoQuestions((prev) =>
                                      prev.map((it, idx) =>
                                        idx === qIdx ? { ...it, optionB: val } : it
                                      )
                                    );
                                  }}
                                />
                                <input
                                  className="input"
                                  placeholder="Option C (Optional)"
                                  value={qItem.optionC}
                                  onChange={(e) => {
                                    const val = e.target.value;
                                    setModDemoQuestions((prev) =>
                                      prev.map((it, idx) =>
                                        idx === qIdx ? { ...it, optionC: val } : it
                                      )
                                    );
                                  }}
                                />
                                <input
                                  className="input"
                                  placeholder="Option D (Optional)"
                                  value={qItem.optionD}
                                  onChange={(e) => {
                                    const val = e.target.value;
                                    setModDemoQuestions((prev) =>
                                      prev.map((it, idx) =>
                                        idx === qIdx ? { ...it, optionD: val } : it
                                      )
                                    );
                                  }}
                                />
                              </div>
                            </div>
                          ))}

                          <div style={{ marginTop: 10 }}>
                            <button
                              type="button"
                              className="btn btn-outline"
                              style={{
                                background: '#ffffff',
                                color: '#1d4ed8',
                                borderColor: '#bfdbfe',
                                fontWeight: 700,
                                fontSize: 12.5,
                              }}
                              onClick={() =>
                                setModDemoQuestions((prev) => [
                                  ...prev,
                                  { ...EMPTY_DEMO_QUESTION },
                                ])
                              }
                            >
                              <Plus size={14} /> Add Question #{modDemoQuestions.length + 1}
                            </button>
                          </div>
                        </div>
                      )}

                      <div className="row" style={{ marginTop: 16, justifyContent: 'flex-end', gap: 10 }}>
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => setShowUploadModal(false)}
                        >
                          Cancel
                        </button>
                        <button
                          type="submit"
                          className="btn btn-primary"
                          disabled={isUploadingFile}
                        >
                          <UploadCloud size={16} />{' '}
                          {isUploadingFile
                            ? 'Uploading...'
                            : 'Upload & Publish Lesson'}
                        </button>
                      </div>
                    </form>
                  </div>
                </div>
              </div>
            )}
          </>
        )}

        {activeTab === 'assessment' && (
          <AssessmentBankPanel
            banks={banks}
            apiBaseUrl={API_BASE_URL}
            token={adminUser?.mode === 'LIVE' ? adminUser.token : undefined}
          />
        )}

        {activeTab === 'grooming' && (
          <>
            <div className="topbar">
              <div>
                <h2>Grooming Video Review Queue</h2>
                <p>
                  Verify formal dress-code videos uploaded to AWS S3 before
                  unlocking NISM stage.
                </p>
              </div>
            </div>

            <div className="stack">
              {groomingQueue.map((item) => (
                <div className="card stack" key={item.id}>
                  <div className="row" style={{ justifyContent: 'space-between' }}>
                    <div>
                      <strong>{item.candidateName}</strong> ({item.loginId}) •{' '}
                      {item.bankName}
                      <div style={{ fontSize: 12.5, color: '#475569' }}>
                        S3 Key: {item.videoS3Key} • Submitted {item.submittedAt}
                      </div>
                    </div>
                    <span
                      className={`pill ${
                        item.status === 'APPROVED'
                          ? 'pill-ready'
                          : item.status === 'REJECTED'
                          ? 'pill-rejected'
                          : 'pill-pending'
                      }`}
                    >
                      {item.status}
                    </span>
                  </div>

                  {item.status === 'PENDING' && (
                    <div className="row">
                      <input
                        className="input"
                        style={{ maxWidth: 160 }}
                        type="number"
                        min={0}
                        max={100}
                        value={groomingScores[item.id] ?? '88'}
                        onChange={(e) =>
                          setGroomingScores((prev) => ({
                            ...prev,
                            [item.id]: e.target.value,
                          }))
                        }
                        placeholder="Score %"
                      />
                      <button
                        className="btn btn-success"
                        onClick={() => handleGroomingDecision(item, true)}
                      >
                        <CheckCircle2 size={16} /> Approve &amp; Unlock NISM
                      </button>
                      <button
                        className="btn btn-danger"
                        onClick={() => handleGroomingDecision(item, false)}
                      >
                        <XCircle size={16} /> Reject (Request Re-upload)
                      </button>
                    </div>
                  )}

                  {item.remarks && (
                    <div style={{ fontSize: 13, color: '#475569' }}>
                      Remarks: {item.remarks}{' '}
                      {item.score != null ? `(${item.score}%)` : ''}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </>
        )}

        {activeTab === 'nism' && (
          <>
            <div className="topbar">
              <div>
                <h2>NISM Result Verification Queue</h2>
                <p>
                  Verify NISM exam result screenshots to calculate Overall Score,
                  mark Interview Ready, and generate FIC Certificates.
                </p>
              </div>
            </div>

            <div className="stack">
              {nismQueue.map((item) => (
                <div className="card stack" key={item.id}>
                  <div className="row" style={{ justifyContent: 'space-between' }}>
                    <div>
                      <strong>{item.candidateName}</strong> ({item.loginId}) •{' '}
                      {item.bankName}
                      <div style={{ fontSize: 12.5, color: '#475569' }}>
                        Cert No: {item.certificateNo} • Claimed Score:{' '}
                        {item.claimedScore}% • S3: {item.screenshotS3Key}
                      </div>
                    </div>
                    <span
                      className={`pill ${
                        item.status === 'APPROVED'
                          ? 'pill-ready'
                          : item.status === 'REJECTED'
                          ? 'pill-rejected'
                          : 'pill-pending'
                      }`}
                    >
                      {item.status}
                    </span>
                  </div>

                  {item.status === 'PENDING' && (
                    <div className="row">
                      <input
                        className="input"
                        style={{ maxWidth: 160 }}
                        type="number"
                        min={0}
                        max={100}
                        value={nismScores[item.id] ?? String(item.claimedScore)}
                        onChange={(e) =>
                          setNismScores((prev) => ({
                            ...prev,
                            [item.id]: e.target.value,
                          }))
                        }
                        placeholder="Verified Score %"
                      />
                      <button
                        className="btn btn-success"
                        onClick={() => handleNismDecision(item, true)}
                      >
                        <CheckCircle2 size={16} /> Verify &amp; Calculate Final
                        Score
                      </button>
                      <button
                        className="btn btn-danger"
                        onClick={() => handleNismDecision(item, false)}
                      >
                        <XCircle size={16} /> Reject
                      </button>
                    </div>
                  )}

                  {item.remarks && (
                    <div style={{ fontSize: 13, color: '#475569' }}>
                      Remarks: {item.remarks}{' '}
                      {item.verifiedScore != null
                        ? `(Verified: ${item.verifiedScore}%)`
                        : ''}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </>
        )}

        {activeTab === 'mock_videos' && (
          <>
            <div className="topbar">
              <div>
                <h2>AI Mock Interviews</h2>
                <p>
                  Watch live WebRTC interviews, review recorded candidate videos,
                  and manage the AI interviewer question bank.
                </p>
              </div>
              {adminUser.mode === 'LIVE' && adminUser.token && (
                <button
                  className="btn btn-outline"
                  onClick={() => loadLiveBanksAndModules(adminUser.token!)}
                >
                  Refresh Data
                </button>
              )}
            </div>

            <div className="subtabs">
              <button
                type="button"
                className={`subtab-btn ${mockSubTab === 'live' ? 'active' : ''}`}
                onClick={() => setMockSubTab('live')}
              >
                <Video size={15} /> Live Monitor &amp; Recordings
                <span className="subtab-count">
                  {liveSessions.length > 0
                    ? `${liveSessions.length} LIVE`
                    : mockRecordings.length}
                </span>
              </button>
              <button
                type="button"
                className={`subtab-btn ${mockSubTab === 'questions' ? 'active' : ''}`}
                onClick={() => setMockSubTab('questions')}
              >
                <BookOpen size={15} /> AI Question Bank
                <span className="subtab-count">{mockQuestions.length}</span>
              </button>
            </div>

            {mockSubTab === 'live' && (
              <>
                {/* LIVE Interview Monitor (Auto-polls every 3s) */}
                <div
                  className="card"
                  style={{
                    marginBottom: 22,
                    background: 'linear-gradient(135deg, #091e3a 0%, #0f172a 100%)',
                    color: '#f8fafc',
                    border:
                      liveSessions.length > 0
                        ? '2px solid #ef4444'
                        : '1px solid #1e293b',
                  }}
                >
                  <div
                    className="row"
                    style={{
                      justifyContent: 'space-between',
                      marginBottom: liveSessions.length > 0 ? 14 : 6,
                    }}
                  >
                    <div className="row" style={{ gap: 10 }}>
                      <span
                        style={{
                          width: 10,
                          height: 10,
                          borderRadius: '50%',
                          background: liveSessions.length > 0 ? '#ef4444' : '#22c55e',
                          display: 'inline-block',
                          boxShadow:
                            liveSessions.length > 0
                              ? '0 0 0 4px rgba(239,68,68,0.25)'
                              : '0 0 0 4px rgba(34,197,94,0.2)',
                        }}
                      />
                      <h3 style={{ fontSize: 15.5, color: '#fff', margin: 0 }}>
                        LIVE Interview Monitor ({liveSessions.length} Active Now)
                      </h3>
                    </div>
                    <span style={{ fontSize: 11.5, color: '#94a3b8' }}>
                      WebRTC Real-Time Stream • Auto-polling 3s
                    </span>
                  </div>

                  {liveSessions.length === 0 ? (
                    <p style={{ fontSize: 13, color: '#94a3b8', margin: 0 }}>
                      When any candidate joins their Mock Interview on mobile/web,
                      you can watch their live camera video &amp; hear voice audio
                      right here in real time.
                    </p>
                  ) : (
                    <div className="stack" style={{ gap: 12 }}>
                      {liveSessions.map((s) => (
                        <div
                          key={s.loginId}
                          style={{
                            display: 'flex',
                            gap: 16,
                            alignItems: 'center',
                            padding: 16,
                            borderRadius: 12,
                            background: 'rgba(30, 41, 59, 0.85)',
                            border: '1px solid rgba(255,255,255,0.08)',
                            flexWrap: 'wrap',
                          }}
                        >
                          {s.snapshotBase64 ? (
                            <img
                              src={toSnapshotSrc(s.snapshotBase64)}
                              alt={s.candidateName}
                              style={{
                                width: 104,
                                height: 128,
                                objectFit: 'cover',
                                borderRadius: 10,
                                border: '2px solid #ef4444',
                              }}
                            />
                          ) : (
                            <div
                              style={{
                                width: 104,
                                height: 128,
                                borderRadius: 10,
                                background: '#0f172a',
                                border: '1px solid #334155',
                                display: 'flex',
                                alignItems: 'center',
                                justifyContent: 'center',
                                color: '#94a3b8',
                                fontSize: 11,
                                fontWeight: 700,
                              }}
                            >
                              LIVE CAM
                            </div>
                          )}
                          <div style={{ flex: 1, minWidth: 240 }}>
                            <div
                              className="row"
                              style={{ gap: 8, marginBottom: 8, flexWrap: 'wrap' }}
                            >
                              <span
                                className="pill"
                                style={{
                                  background: '#ef4444',
                                  color: '#fff',
                                  fontWeight: 700,
                                }}
                              >
                                ● LIVE •{' '}
                                {String(Math.floor(s.elapsedSeconds / 60)).padStart(
                                  2,
                                  '0'
                                )}
                                :{String(s.elapsedSeconds % 60).padStart(2, '0')}
                              </span>
                              <span className="pill pill-progress">
                                Question {s.currentTurn} / {s.maxTurns}
                              </span>
                              {s.recordingVideo && (
                                <span className="pill pill-ready">
                                  REC VIDEO + AUDIO
                                </span>
                              )}
                            </div>
                            <div style={{ fontWeight: 700, fontSize: 15.5 }}>
                              {s.candidateName} ({s.loginId}) • {s.bankName}
                            </div>
                            <div
                              style={{
                                fontSize: 13,
                                color: '#cbd5e1',
                                marginTop: 6,
                              }}
                            >
                              <strong>Current Question:</strong>{' '}
                              {s.currentQuestion || 'Preparing interview...'}
                            </div>
                            <div
                              style={{
                                fontSize: 12,
                                color: '#38bdf8',
                                marginTop: 4,
                              }}
                            >
                              Live Status: {s.phase}
                            </div>
                            <div className="row" style={{ marginTop: 12, gap: 8 }}>
                              {watchingLoginId === s.loginId ? (
                                <button
                                  type="button"
                                  className="btn btn-outline"
                                  style={{
                                    background: '#fff',
                                    color: '#0f172a',
                                  }}
                                  onClick={stopWatchingLive}
                                >
                                  Stop Live Watch
                                </button>
                              ) : (
                                <button
                                  type="button"
                                  className="btn"
                                  style={{ background: '#ef4444', color: '#fff' }}
                                  onClick={() => startWatchingLive(s.loginId)}
                                >
                                  <Video size={14} /> Watch Live Video + Audio
                                </button>
                              )}
                            </div>
                          </div>
                          {watchingLoginId === s.loginId && (
                            <div
                              style={{
                                width: '100%',
                                marginTop: 14,
                                background: '#000',
                                borderRadius: 12,
                                overflow: 'hidden',
                                border: '2px solid #ef4444',
                              }}
                            >
                              <div
                                className="row"
                                style={{
                                  justifyContent: 'space-between',
                                  padding: '10px 14px',
                                  background: '#0f172a',
                                  fontSize: 12,
                                }}
                              >
                                <span style={{ color: '#ef4444', fontWeight: 800 }}>
                                  ● LIVE STREAM • {watchStatus || 'Connecting...'}
                                </span>
                                <div className="row" style={{ gap: 8 }}>
                                  <button
                                    type="button"
                                    className="btn btn-outline"
                                    style={{ padding: '4px 10px', fontSize: 11.5 }}
                                    onClick={() => startWatchingLive(s.loginId)}
                                  >
                                    Reconnect
                                  </button>
                                  <span style={{ color: '#94a3b8' }}>
                                    YouTube-Style Real-Time Stream
                                  </span>
                                </div>
                              </div>
                              <video
                                ref={attachLiveVideoEl}
                                autoPlay
                                playsInline
                                controls
                                poster={s.snapshotBase64 ? toSnapshotSrc(s.snapshotBase64) : undefined}
                                style={{
                                  width: '100%',
                                  aspectRatio: '16 / 9',
                                  maxHeight: 420,
                                  background: '#000',
                                  display: 'block',
                                }}
                              />
                            </div>
                          )}
                        </div>
                      ))}
                    </div>
                  )}
                </div>

                <div className="card-header" style={{ marginBottom: 12 }}>
                  <div>
                    <h3 className="card-title">
                      Candidate Recorded Interview Videos ({mockRecordings.length})
                    </h3>
                    <p className="card-subtitle">
                      Full recorded MP4 video &amp; AI rubric evaluations saved after each interview
                    </p>
                  </div>
                </div>

                {mockRecordings.length === 0 ? (
                  <div className="card" style={{ textAlign: 'center', padding: 40 }}>
                    <Video
                      size={36}
                      color="#64748b"
                      style={{ marginBottom: 10 }}
                    />
                    <h3 style={{ fontSize: 16, marginBottom: 6 }}>
                      No Mock Interview Recordings Yet
                    </h3>
                    <p style={{ fontSize: 13, color: '#64748b' }}>
                      When a candidate completes their Live AI Mock Interview in the
                      Candidate App, their recorded video &amp; AI scorecard will
                      automatically appear here.
                    </p>
                  </div>
                ) : (
                  <div className="video-grid">
                    {mockRecordings.map((item) => (
                      <div className="card stack" key={item.id}>
                        <div
                          className="row"
                          style={{
                            justifyContent: 'space-between',
                            alignItems: 'flex-start',
                            gap: 10,
                          }}
                        >
                          <div>
                            <div style={{ fontWeight: 700, fontSize: 15 }}>
                              {item.candidateName}{' '}
                              <span style={{ color: '#64748b', fontWeight: 500 }}>
                                ({item.loginId})
                              </span>
                            </div>
                            <div style={{ fontSize: 12, color: '#64748b', marginTop: 2 }}>
                              {item.bankName} •{' '}
                              {item.completedAt
                                ? new Date(item.completedAt).toLocaleString()
                                : ''}{' '}
                              • {item.evaluationMode}
                            </div>
                          </div>
                          <span
                            className={`pill ${
                              item.passed ? 'pill-ready' : 'pill-rejected'
                            }`}
                          >
                            {item.overallScore.toFixed(1)}% •{' '}
                            {item.passed ? 'PASSED' : 'RETRY'}
                          </span>
                        </div>

                        <div className="row" style={{ gap: 6 }}>
                          <span className="pill pill-progress">
                            Comm {item.communicationScore.toFixed(0)}%
                          </span>
                          <span className="pill pill-progress">
                            Domain {item.domainScore.toFixed(0)}%
                          </span>
                          <span className="pill pill-progress">
                            Conf {item.confidenceScore.toFixed(0)}%
                          </span>
                        </div>

                        {item.recordingUrl ? (
                          <div
                            style={{
                              background: '#000',
                              borderRadius: 12,
                              overflow: 'hidden',
                              border: '1px solid #1e293b',
                            }}
                          >
                            <video
                              controls
                              playsInline
                              preload="metadata"
                              src={item.recordingUrl}
                              style={{
                                width: '100%',
                                aspectRatio: '16 / 9',
                                maxHeight: 340,
                                display: 'block',
                                background: '#000',
                              }}
                            />
                            <div
                              className="row"
                              style={{
                                padding: '9px 14px',
                                justifyContent: 'space-between',
                                background: '#0f172a',
                              }}
                            >
                              <span style={{ fontSize: 12, color: '#cbd5e1', fontWeight: 600 }}>
                                Full Continuous Video + Audio Recording
                              </span>
                              <a
                                href={item.recordingUrl}
                                target="_blank"
                                rel="noreferrer"
                                className="btn btn-outline"
                                style={{
                                  padding: '4px 10px',
                                  fontSize: 12,
                                  textDecoration: 'none',
                                }}
                              >
                                <ExternalLink size={13} /> Open / Download
                              </a>
                            </div>
                          </div>
                        ) : (
                          <div
                            style={{
                              padding: '10px 14px',
                              borderRadius: 10,
                              background: '#f8fafc',
                              border: '1px solid #e2e8f0',
                              fontSize: 12.5,
                              color: '#64748b',
                            }}
                          >
                            No video uploaded for this earlier attempt — complete a new interview on the latest build to watch full video playback.
                          </div>
                        )}

                        {item.feedback && (
                          <div style={{ fontSize: 12.5, color: '#334155', lineHeight: 1.5 }}>
                            <strong>AI Feedback:</strong> {item.feedback}
                          </div>
                        )}
                      </div>
                    ))}
                  </div>
                )}
              </>
            )}

            {mockSubTab === 'questions' && (
              <>
                <div className="card" style={{ marginBottom: 20 }}>
                  <div className="card-header">
                    <div>
                      <h3 className="card-title">
                        Add Question to AI Interviewer
                      </h3>
                      <p className="card-subtitle">
                        Priya AI speaks only these Admin questions in sequence for the selected Partner Bank.
                      </p>
                    </div>
                  </div>
                  <form onSubmit={handleAddMockQuestion}>
                    <div className="form-grid" style={{ marginBottom: 12 }}>
                      <div>
                        <label
                          style={{
                            display: 'block',
                            fontSize: 12,
                            fontWeight: 600,
                            marginBottom: 4,
                            color: '#475569',
                          }}
                        >
                          Partner Bank
                        </label>
                        <select
                          className="select"
                          value={mqBankId}
                          onChange={(e) => setMqBankId(e.target.value)}
                        >
                          {banks.map((b) => (
                            <option key={b.id} value={b.id}>
                              {b.name}
                            </option>
                          ))}
                        </select>
                      </div>
                      <div>
                        <label
                          style={{
                            display: 'block',
                            fontSize: 12,
                            fontWeight: 600,
                            marginBottom: 4,
                            color: '#475569',
                          }}
                        >
                          Question Category
                        </label>
                        <select
                          className="select"
                          value={mqCategory}
                          onChange={(e) => setMqCategory(e.target.value)}
                        >
                          <option value="Self Introduction">Self Introduction</option>
                          <option value="Banking Domain">Banking Domain</option>
                          <option value="Sales & Customer Handling">
                            Sales &amp; Customer Handling
                          </option>
                          <option value="Compliance & KYC">Compliance &amp; KYC</option>
                          <option value="HR & Behavioral">HR &amp; Behavioral</option>
                        </select>
                      </div>
                    </div>
                    <div className="stack" style={{ gap: 10 }}>
                      <input
                        className="input"
                        placeholder="Enter exact interview question (e.g. Why do you want to join HDFC Life?)"
                        value={mqText}
                        onChange={(e) => setMqText(e.target.value)}
                        required
                      />
                      <textarea
                        className="input"
                        rows={3}
                        placeholder="Enter Sample / Preparation Answer for candidates to study before attending the AI Interview..."
                        value={mqAnswer}
                        onChange={(e) => setMqAnswer(e.target.value)}
                      />
                      <div>
                        <button type="submit" className="btn btn-primary">
                          <Plus size={16} /> Add Question &amp; Answer
                        </button>
                      </div>
                    </div>
                    {mqStatus && (
                      <div
                        style={{
                          marginTop: 12,
                          padding: '9px 12px',
                          borderRadius: 8,
                          background: '#d1fae5',
                          color: '#065f46',
                          fontSize: 12.5,
                          fontWeight: 600,
                        }}
                      >
                        {mqStatus}
                      </div>
                    )}
                  </form>
                </div>

                <div className="card">
                  <div className="card-header">
                    <div>
                      <h3 className="card-title">
                        Configured Interview Questions ({mockQuestions.length})
                      </h3>
                      <p className="card-subtitle">
                        Filter by partner bank or search question text
                      </p>
                    </div>
                    <div className="row" style={{ gap: 8 }}>
                      <select
                        className="select"
                        style={{ width: 170 }}
                        value={mqBankFilter}
                        onChange={(e) => setMqBankFilter(e.target.value)}
                      >
                        <option value="ALL">All Banks</option>
                        {banks.map((b) => (
                          <option key={b.id} value={b.name}>
                            {b.name}
                          </option>
                        ))}
                      </select>
                      <input
                        className="input"
                        style={{ width: 220 }}
                        placeholder="Search questions..."
                        value={mqSearch}
                        onChange={(e) => setMqSearch(e.target.value)}
                      />
                    </div>
                  </div>

                  {mockQuestions.length === 0 ? (
                    <p style={{ fontSize: 13, color: '#64748b', padding: '16px 0' }}>
                      No custom questions uploaded yet. Add your first question above.
                    </p>
                  ) : (
                    <div className="table-wrap">
                      <table className="table">
                        <thead>
                          <tr>
                            <th style={{ width: 64 }}>Order</th>
                            <th style={{ width: 140 }}>Bank</th>
                            <th style={{ width: 190 }}>Category</th>
                            <th>Question Asked by AI</th>
                            <th style={{ width: 96, textAlign: 'right' }}>Action</th>
                          </tr>
                        </thead>
                        <tbody>
                          {mockQuestions
                            .filter((q) => {
                              if (mqBankFilter !== 'ALL' && q.bankName !== mqBankFilter) {
                                return false;
                              }
                              const s = mqSearch.trim().toLowerCase();
                              if (!s) return true;
                              return (
                                q.questionText.toLowerCase().includes(s) ||
                                q.category.toLowerCase().includes(s)
                              );
                            })
                            .map((q, idx) => (
                              <tr key={q.id}>
                                <td>
                                  <span className="q-num">Q{idx + 1}</span>
                                </td>
                                <td style={{ color: '#475569', fontWeight: 500 }}>
                                  {q.bankName}
                                </td>
                                <td>
                                  <span className="pill pill-progress">
                                    {q.category}
                                  </span>
                                </td>
                                <td style={{ fontWeight: 500, color: '#0f172a' }}>
                                  <div>{q.questionText}</div>
                                  {q.sampleAnswer && (
                                    <div
                                      style={{
                                        marginTop: 6,
                                        padding: '8px 10px',
                                        borderRadius: 8,
                                        background: '#f0fdf4',
                                        border: '1px solid #bbf7d0',
                                        fontSize: 12.5,
                                        fontWeight: 400,
                                        color: '#166534',
                                        lineHeight: 1.45,
                                      }}
                                    >
                                      <strong>Prep Answer:</strong> {q.sampleAnswer}
                                    </div>
                                  )}
                                </td>
                                <td style={{ textAlign: 'right' }}>
                                  <button
                                    type="button"
                                    className="btn-icon-danger"
                                    onClick={() => handleDeleteMockQuestion(q.id)}
                                  >
                                    <Trash2 size={14} /> Delete
                                  </button>
                                </td>
                              </tr>
                            ))}
                        </tbody>
                      </table>
                    </div>
                  )}
                </div>
              </>
            )}
          </>
        )}
        </div>

        {/* Candidate Detailed Progress Report Modal */}
        {progressModal && (
          <div
            onClick={() => setProgressModal(null)}
            style={{
              position: 'fixed',
              inset: 0,
              background: 'rgba(15, 23, 42, 0.62)',
              zIndex: 9999,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              padding: 18,
            }}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              style={{
                width: '100%',
                maxWidth: 700,
                maxHeight: '88vh',
                overflowY: 'auto',
                background: '#ffffff',
                borderRadius: 20,
                padding: '24px 24px',
                boxShadow: '0 24px 60px rgba(15,23,42,0.28)',
              }}
            >
              {(() => {
                const cand = progressModal.candidate;
                const prog = computeCandidateCompletion(cand, contentItems);
                const doneIds = new Set(cand.completedModuleIds ?? []);
                const allLessonsDone =
                  Boolean(cand.bankPrepCompleted) ||
                  cand.currentStage !== 'BANK_PREP';
                const bestAttempt = progressModal.assessmentAttempts.reduce<
                  CandidateDetailedProgressModalData['assessmentAttempts'][number] | null
                >(
                  (best, a) =>
                    !best || a.scorePercent > best.scorePercent ? a : best,
                  null
                );
                const latestMock = progressModal.mockInterviews[0];
                const latestGroom = progressModal.groomingSubmissions[0];
                const latestNism = progressModal.nismSubmissions[0];

                return (
                  <>
                    <div
                      className="row"
                      style={{
                        justifyContent: 'space-between',
                        alignItems: 'flex-start',
                        marginBottom: 16,
                      }}
                    >
                      <div>
                        <h3 style={{ margin: 0, fontSize: 19, fontWeight: 800 }}>
                          {cand.fullName} — Training Progress Report
                        </h3>
                        <div style={{ fontSize: 13, color: '#64748b', marginTop: 3 }}>
                          Mobile Login:{' '}
                          <strong>
                            {formatCandidateMobileLogin(cand.loginId, cand.phone)}
                          </strong>{' '}
                          • {cand.bankName}
                        </div>
                      </div>
                      <button
                        type="button"
                        className="btn btn-outline"
                        style={{ padding: '6px 12px' }}
                        onClick={() => setProgressModal(null)}
                      >
                        Close ✕
                      </button>
                    </div>

                    {/* Overall Completion Banner */}
                    <div
                      style={{
                        padding: 16,
                        borderRadius: 14,
                        background:
                          'linear-gradient(135deg, #0b193d 0%, #1d4ed8 100%)',
                        color: '#ffffff',
                        marginBottom: 18,
                      }}
                    >
                      <div
                        className="row"
                        style={{ justifyContent: 'space-between', marginBottom: 8 }}
                      >
                        <span style={{ fontWeight: 700, fontSize: 14 }}>
                          {prog.stageLabel}
                        </span>
                        <span style={{ fontWeight: 800, fontSize: 18 }}>
                          {prog.percent}% Complete
                        </span>
                      </div>
                      <div
                        style={{
                          height: 9,
                          borderRadius: 999,
                          background: 'rgba(255,255,255,0.2)',
                          overflow: 'hidden',
                        }}
                      >
                        <div
                          style={{
                            width: `${prog.percent}%`,
                            height: '100%',
                            background: '#38bdf8',
                            borderRadius: 999,
                          }}
                        />
                      </div>
                    </div>

                    {/* Stage 1 Lesson-by-Lesson Checklist */}
                    <div style={{ marginBottom: 18 }}>
                      <div
                        style={{
                          fontWeight: 800,
                          fontSize: 14,
                          color: '#0f172a',
                          marginBottom: 8,
                        }}
                      >
                        1. Course Videos &amp; PDFs ({prog.doneLessons} /{' '}
                        {progressModal.bankLessons.length} Completed)
                      </div>
                      {progressModal.bankLessons.length === 0 ? (
                        <div style={{ fontSize: 13, color: '#64748b' }}>
                          No lessons uploaded for {cand.bankName} yet.
                        </div>
                      ) : (
                        <div
                          style={{
                            display: 'grid',
                            gap: 8,
                          }}
                        >
                          {progressModal.bankLessons.map((les, idx) => {
                            const isDone = allLessonsDone || doneIds.has(les.id);
                            return (
                              <div
                                key={les.id}
                                style={{
                                  display: 'flex',
                                  alignItems: 'center',
                                  justifyContent: 'space-between',
                                  padding: '10px 12px',
                                  borderRadius: 10,
                                  border: `1px solid ${
                                    isDone ? '#bbf7d0' : '#e2e8f0'
                                  }`,
                                  background: isDone ? '#f0fdf4' : '#f8fafc',
                                }}
                              >
                                <div style={{ fontSize: 13, fontWeight: 600 }}>
                                  Lesson {idx + 1} (Day {les.dayNumber}
                                  {les.dayTitle ? ` • ${les.dayTitle}` : ''}):{' '}
                                  <strong>{les.title}</strong>
                                </div>
                                <span
                                  className={`pill ${
                                    isDone ? 'pill-ready' : 'pill-pending'
                                  }`}
                                >
                                  {isDone ? '✓ Completed' : 'Pending'}
                                </span>
                              </div>
                            );
                          })}
                        </div>
                      )}
                    </div>

                    {/* Stages 2 to 7 Summary Grid */}
                    <div
                      style={{
                        fontWeight: 800,
                        fontSize: 14,
                        color: '#0f172a',
                        marginBottom: 8,
                      }}
                    >
                      2. Stage-by-Stage Milestones
                    </div>
                    <div
                      style={{
                        display: 'grid',
                        gridTemplateColumns:
                          'repeat(auto-fit, minmax(260px, 1fr))',
                        gap: 10,
                      }}
                    >
                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 2 • Bank Assessment
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {bestAttempt
                            ? `${bestAttempt.scorePercent}% (${
                                bestAttempt.passed ? 'Passed' : 'Failed'
                              } • ${progressModal.assessmentAttempts.length} attempts)`
                            : 'Not Attempted Yet'}
                        </div>
                      </div>

                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 3 • Self Introduction
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {cand.selfIntroScript
                            ? '✓ Submitted'
                            : 'Pending'}
                        </div>
                      </div>

                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 4 • AI Mock Interview
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {latestMock
                            ? `${latestMock.overallScore}% (${
                                latestMock.passed ? 'Passed' : 'Needs Retry'
                              })`
                            : 'Not Taken Yet'}
                        </div>
                      </div>

                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 5 • Grooming Video
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {latestGroom
                            ? `${latestGroom.reviewStatus}${
                                latestGroom.score != null
                                  ? ` (${latestGroom.score}%)`
                                  : ''
                              }`
                            : 'Not Submitted'}
                        </div>
                      </div>

                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 6 • NISM Verification
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {latestNism
                            ? `${latestNism.verificationStatus}${
                                latestNism.verifiedScore != null
                                  ? ` (${latestNism.verifiedScore}%)`
                                  : ''
                              }`
                            : 'Not Submitted'}
                        </div>
                      </div>

                      <div
                        style={{
                          padding: 12,
                          borderRadius: 12,
                          border: '1px solid #e2e8f0',
                        }}
                      >
                        <div style={{ fontSize: 12, color: '#64748b' }}>
                          Stage 7 • FIC Readiness Certificate
                        </div>
                        <div style={{ fontWeight: 700, fontSize: 14, marginTop: 2 }}>
                          {progressModal.certificateCode ||
                          cand.readinessStatus === 'INTERVIEW_READY'
                            ? `✓ Issued (${
                                progressModal.certificateCode ?? 'Ready'
                              })`
                            : 'Locked (Complete Stages 1–6)'}
                        </div>
                      </div>
                    </div>
                  </>
                );
              })()}
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
