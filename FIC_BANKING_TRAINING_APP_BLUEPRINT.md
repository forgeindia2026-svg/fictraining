# FIC Banking Training App — End-to-End Architecture & Product Blueprint

## 1. Executive Summary

The **FIC Banking Training App** is an end-to-end professional recruitment readiness, training, and certification platform designed to prepare banking candidates for specific partner banks (e.g., **HDFC Bank**, ICICI Bank, Axis Bank) and bring them to **Interview Ready** status.

The ecosystem consists of two core client platforms backed by a centralized enterprise backend:

1. **Admin Website (React.js):** Full operational control panel for onboarding candidates, assigning target banks, managing training content/assessments, reviewing grooming videos and NISM exam screenshots, tracking candidate readiness, and issuing verified certificates.
2. **Candidate Mobile App (Flutter):** Step-by-step guided mobile learning and assessment journey where candidates complete bank preparation, pass gated assessments, prepare self-introductions, attend AI mock interviews, upload grooming videos, study NISM materials, upload NISM results, and download their FIC Training Completion Certificate.

---

## 2. Technology Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **Backend API** | Java 21 + Spring Boot 3.x | Core business logic, workflow state machine, REST APIs, Spring Security (JWT + RBAC) |
| **Admin Website** | React.js (Vite + TypeScript + Tailwind CSS) | Admin dashboard, bank/content CRUD, candidate management, review queues, analytics |
| **Candidate App** | Flutter (Dart) | Cross-platform Android & iOS app with stage progression, media recording/upload, PDF viewer |
| **Database** | PostgreSQL 16 | Relational storage for users, banks, stage progression, questions, attempts, reviews, certificates |
| **Media Storage** | AWS S3 (+ CloudFront optional) | Secure private storage for grooming videos, self-intro recordings, NISM screenshots, and PDF certificates |
| **AI Engine (Phase 2)** | Ollama (Local LLM: Llama 3 / Mistral) + Whisper | Local AI mock interview Q&A generation, speech-to-text, and structured rubric evaluation |
| **PDF Generation** | OpenPDF / iText (Java) | Automated generation of tamper-evident FIC Training Completion Certificates with QR verification |

> **Recommended Delivery Strategy:** Build and launch **Phase 1** (Java Spring Boot Backend + PostgreSQL + AWS S3 + React Admin Website + Flutter Candidate App) end-to-end first, then integrate **Phase 2** (Ollama Local AI Mock Interviewer) cleanly via a pluggable interview evaluation service.

---

## 3. High-Level System Architecture

```mermaid
flowchart TB
    subgraph Clients
        ADMIN["Admin Website (React.js)"]
        MOBILE["Candidate Mobile App (Flutter)"]
    end

    subgraph Backend["Core Backend (Java Spring Boot)"]
        API["REST API Gateway / Controllers"]
        AUTH["Spring Security (JWT + RBAC)"]
        WF["Stage Progression & Scoring Engine"]
        MEDIA["S3 Presigned URL Service"]
        CERT["Certificate PDF & QR Generator"]
        AI_SVC["Interview Service (Phase 1: Manual / Phase 2: Ollama)"]
    end

    subgraph Data_And_Infra["Data, Storage & AI Infrastructure"]
        DB[("PostgreSQL Database")]
        S3[("AWS S3 Private Buckets")]
        OLLAMA["Local AI Server (Ollama + Whisper)"]
    end

    ADMIN -->|HTTPS / JSON| API
    MOBILE -->|HTTPS / JSON| API
    MOBILE -.->|Direct Upload via Presigned URL| S3
    ADMIN -.->|Signed View URL| S3

    API --> AUTH
    API --> WF
    API --> MEDIA
    API --> CERT
    API --> AI_SVC

    WF --> DB
    AUTH --> DB
    CERT --> S3
    MEDIA --> S3
    AI_SVC -.->|Phase 2 Local REST| OLLAMA
```

---

## 4. End-to-End Candidate Workflow (17-Step Gated Pipeline)

Every candidate progresses through a strict **stage-gated state machine**. A stage remains locked until the preceding stage is completed and passed (or verified by Admin).

```mermaid
flowchart TD
    S1["1-2. Admin selects Bank (e.g. HDFC) & creates Candidate Login ID + Password"]
    S2["3. Candidate Logs in via Flutter App"]
    S3["4. Stage 1: Day 1-2 Bank Preparation Modules"]
    S4["5. Stage 2: Bank Assessment Test"]
    D1{"6-7. Assessment Passed?"}
    S5["8. Stage 3: Self Introduction Preparation"]
    S6["9. Stage 4: AI Mock Interview"]
    S7["10-11. Stage 5: Grooming Training & Dress Code Video Upload (S3)"]
    D2{"Admin Grooming Review"}
    S8["12-13. Stage 6: NISM Study Materials & Result Screenshot Upload"]
    D3{"14. Admin NISM Verification"}
    S9["15. Overall Score Calculation Engine"]
    S10["16. Status Updated to INTERVIEW READY"]
    S11["17. FIC Training Completion Certificate Generated"]

    S1 --> S2 --> S3 --> S4 --> D1
    D1 -- "No (Retry Allowed)" --> S4
    D1 -- "Yes (Unlock Next)" --> S5
    S5 --> S6 --> S7 --> D2
    D2 -- "Rejected (Re-upload)" --> S7
    D2 -- "Approved" --> S8 --> D3
    D3 -- "Rejected (Re-upload)" --> S8
    D3 -- "Verified" --> S9 --> S10 --> S11
```

### Detailed Stage Breakdown

| Stage # | Stage Code | Candidate Action | Unlock / Completion Condition | Failure / Retry Behavior |
| :---: | :--- | :--- | :--- | :--- |
| **0** | `ONBOARDED` | Receives credentials from Admin and logs in | Password reset on first login (optional) | Admin can reset credentials |
| **1** | `BANK_PREP` | Studies Day 1 & Day 2 bank-specific materials (HDFC, etc.) | All mandatory lessons marked complete (minimum reading/watch time) | Can revisit materials anytime |
| **2** | `ASSESSMENT` | Attends timed MCQ Bank Assessment | Score ≥ Pass Threshold (e.g., 70%) | Immediate Retry option (configurable max attempts / cooldown) |
| **3** | `SELF_INTRO` | Uses guided template to prepare & submit Self Introduction (text/audio/video) | Submitted & marked complete | Editable before Mock Interview |
| **4** | `MOCK_INTERVIEW` | Attends AI Mock Interview (banking + HR + self-intro questions) | Interview completed & score ≥ threshold | Retry mock interview allowed |
| **5** | `GROOMING` | Completes Grooming training & uploads formal dress-code video | Admin reviews & approves video | Admin rejects with feedback → Candidate re-uploads |
| **6** | `NISM_PREP` | Reads NISM study materials, attends external NISM exam, uploads result screenshot | Admin verifies certificate/scorecard screenshot | Admin rejects with reason → Candidate re-uploads |
| **7** | `INTERVIEW_READY` | Views overall score breakdown & downloads Certificate | All stages passed + Overall Score ≥ threshold | Auto-triggers Certificate PDF generation |

---

## 5. Platform Features & Functional Modules

### 5.1 Admin Website (React.js)
1. **Authentication & Role Management**
   - Super Admin, Training Coordinator, and Verification Reviewer roles.
2. **Bank & Curriculum Management**
   - Create/manage target banks (e.g., HDFC Bank, ICICI Bank, Axis Bank).
   - Upload Day 1 & Day 2 preparation materials (PDFs, videos, slide decks, key banking terms).
   - Upload NISM study materials (chapter-wise PDFs, mock questions).
3. **Candidate Onboarding & Lifecycle**
   - Create individual or bulk candidates (CSV import).
   - Assign target bank and auto-generate Login ID + temporary password.
   - View candidate pipeline board (Kanban/table by stage: Prep, Assessment, Mock, Grooming, NISM, Interview Ready).
4. **Assessment Question Bank**
   - Bank-specific MCQ creation, difficulty tagging, passing percentage, duration, and retry rules.
5. **Verification & Review Queues**
   - **Grooming Video Review Queue:** Stream candidate dress-code video via signed S3 URL, score against rubric (attire, posture, lighting, confidence), Approve or Reject with comments.
   - **NISM Result Verification Queue:** Inspect uploaded NISM scorecard screenshot, enter verified NISM score/certificate number, Approve or Reject with comments.
6. **Scoring, Readiness & Certificates**
   - Live leaderboard & "Interview Ready" candidate pool filterable by bank and overall score.
   - Download/revoke/verify generated FIC Training Completion Certificates.
7. **Analytics Dashboard**
   - Total candidates, pass rates per stage, average assessment/interview scores, bottleneck alerts, and bank-wise readiness counts.

### 5.2 Candidate Mobile App (Flutter)
1. **Login & Profile**
   - Login with Admin-issued ID & Password, view assigned Bank badge (e.g., HDFC Bank), and overall progress ring.
2. **Stage-Locked Home Roadmap**
   - Visual stepper showing Completed, Current (Active), Pending Review, and Locked stages.
3. **Day 1–2 Bank Preparation**
   - Structured Day 1 & Day 2 modules, built-in PDF/video viewer, progress checkpoints.
4. **Assessment Engine**
   - Countdown timer, question navigator, instant score card, pass celebration or **Retry** button with attempt history.
5. **Self-Introduction Studio**
   - Guided prompt builder (Name, Education, Strengths, Why Banking, Why HDFC), teleprompter/script view, practice recording.
6. **AI Mock Interview**
   - Interactive banking + HR interview session, response recording (text/voice), detailed feedback & score report.
7. **Grooming & Video Upload**
   - Dress code do's & don'ts checklist, in-app camera/gallery picker, compressed upload directly to AWS S3 with progress bar, review status tracker.
8. **NISM Module & Result Upload**
   - Study materials reader + NISM exam result screenshot upload + verification status tracker.
9. **Readiness Badge & Certificate**
   - Overall Score summary card, **"Interview Ready"** verified badge, and one-tap PDF download/share for the FIC Training Completion Certificate.

---

## 6. Database Schema Design (PostgreSQL)

```mermaid
erDiagram
    USERS ||--o| CANDIDATE_PROFILES : has
    BANKS ||--o{ CANDIDATE_PROFILES : assigned_to
    BANKS ||--o{ TRAINING_MODULES : contains
    BANKS ||--o{ ASSESSMENTS : has
    ASSESSMENTS ||--o{ QUESTIONS : contains
    CANDIDATE_PROFILES ||--o{ MODULE_PROGRESS : tracks
    CANDIDATE_PROFILES ||--o{ ASSESSMENT_ATTEMPTS : takes
    CANDIDATE_PROFILES ||--o{ MOCK_INTERVIEWS : attends
    CANDIDATE_PROFILES ||--o{ GROOMING_SUBMISSIONS : uploads
    CANDIDATE_PROFILES ||--o{ NISM_SUBMISSIONS : uploads
    CANDIDATE_PROFILES ||--o| CERTIFICATES : earns

    USERS {
        uuid id PK
        varchar login_id UK
        varchar password_hash
        varchar full_name
        varchar email
        varchar phone
        varchar role
        boolean is_active
        timestamp created_at
    }

    BANKS {
        uuid id PK
        varchar name UK
        varchar code UK
        text description
        varchar logo_s3_key
        boolean is_active
    }

    CANDIDATE_PROFILES {
        uuid id PK
        uuid user_id FK
        uuid bank_id FK
        varchar current_stage
        varchar readiness_status
        numeric overall_score
        timestamp interview_ready_at
    }

    TRAINING_MODULES {
        uuid id PK
        uuid bank_id FK
        varchar category
        int day_number
        varchar title
        varchar content_type
        varchar s3_key
        int sequence_order
    }

    MODULE_PROGRESS {
        uuid id PK
        uuid candidate_id FK
        uuid module_id FK
        varchar status
        timestamp completed_at
    }

    ASSESSMENTS {
        uuid id PK
        uuid bank_id FK
        varchar title
        int duration_minutes
        int pass_percentage
        int max_retries
    }

    QUESTIONS {
        uuid id PK
        uuid assessment_id FK
        text question_text
        jsonb options
        varchar correct_option
    }

    ASSESSMENT_ATTEMPTS {
        uuid id PK
        uuid candidate_id FK
        uuid assessment_id FK
        int attempt_number
        numeric score_percentage
        boolean passed
        jsonb answers
        timestamp submitted_at
    }

    MOCK_INTERVIEWS {
        uuid id PK
        uuid candidate_id FK
        varchar evaluation_mode
        jsonb transcript
        numeric communication_score
        numeric domain_score
        numeric overall_score
        text feedback
        boolean passed
        timestamp completed_at
    }

    GROOMING_SUBMISSIONS {
        uuid id PK
        uuid candidate_id FK
        varchar video_s3_key
        varchar review_status
        numeric score
        text reviewer_remarks
        uuid reviewed_by FK
        timestamp reviewed_at
    }

    NISM_SUBMISSIONS {
        uuid id PK
        uuid candidate_id FK
        varchar screenshot_s3_key
        varchar certificate_no
        numeric verified_score
        varchar verification_status
        text reviewer_remarks
        uuid verified_by FK
        timestamp verified_at
    }

    CERTIFICATES {
        uuid id PK
        uuid candidate_id FK
        varchar certificate_code UK
        varchar pdf_s3_key
        numeric final_score
        timestamp issued_at
    }
```

### Key Enum Values
- `role`: `SUPER_ADMIN`, `ADMIN`, `REVIEWER`, `CANDIDATE`
- `current_stage`: `BANK_PREP`, `ASSESSMENT`, `SELF_INTRO`, `MOCK_INTERVIEW`, `GROOMING`, `NISM_PREP`, `COMPLETED`
- `readiness_status`: `IN_PROGRESS`, `INTERVIEW_READY`, `ON_HOLD`
- `review_status` / `verification_status`: `PENDING`, `APPROVED`, `REJECTED`
- `training_modules.category`: `BANK_PREP`, `GROOMING_GUIDE`, `NISM_MATERIAL`

---

## 7. REST API Specification (Spring Boot)

All protected endpoints use `Authorization: Bearer <JWT>`.

### 7.1 Authentication
- `POST /api/v1/auth/login` — Login with `loginId` & `password`; returns access & refresh tokens + user role.
- `POST /api/v1/auth/refresh` — Refresh expired JWT access token.
- `POST /api/v1/auth/change-password` — Update candidate/admin password.

### 7.2 Admin — Bank & Candidate Management
- `POST /api/v1/admin/banks` | `GET /api/v1/admin/banks` | `PUT /api/v1/admin/banks/{id}`
- `POST /api/v1/admin/candidates` — Create candidate, assign `bankId`, auto-generate `loginId` & password.
- `GET /api/v1/admin/candidates` — Filter by `bankId`, `currentStage`, `readinessStatus`, search query.
- `GET /api/v1/admin/candidates/{id}/timeline` — Full audit trail and scores across all stages.
- `POST /api/v1/admin/modules` — Upload/register Day 1–2 bank prep, grooming, or NISM study materials.
- `POST /api/v1/admin/assessments` — Create assessment & question bank for a target bank.

### 7.3 Candidate — Learning & Assessment Flow
- `GET /api/v1/candidate/dashboard` — Current stage, unlocked stages, assigned bank info, overall progress.
- `GET /api/v1/candidate/modules?category=BANK_PREP` — Fetch assigned bank's Day 1–2 materials.
- `POST /api/v1/candidate/modules/{moduleId}/complete` — Mark module done; auto-unlocks `ASSESSMENT` when all mandatory modules finish.
- `POST /api/v1/candidate/assessments/{assessmentId}/start` — Start timed attempt and return randomized questions.
- `POST /api/v1/candidate/assessments/attempts/{attemptId}/submit` — Grade answers, return pass/fail; unlock `SELF_INTRO` on pass or allow retry on fail.
- `PUT /api/v1/candidate/self-intro` — Save/update self-introduction script & optional practice recording key; unlocks `MOCK_INTERVIEW`.

### 7.4 Mock Interview
- `POST /api/v1/candidate/mock-interviews/start` — Initialize interview session (bank-tailored questions).
- `POST /api/v1/candidate/mock-interviews/{id}/answer` — Submit answer (text or audio S3 key).
- `POST /api/v1/candidate/mock-interviews/{id}/complete` — Trigger evaluation (Phase 1 rubric / Phase 2 Ollama) and unlock `GROOMING` on pass.

### 7.5 Media Upload (AWS S3 Presigned Flow)
- `POST /api/v1/media/presigned-upload` — Validates MIME type & size, returns short-lived S3 PUT URL and `s3Key`.
- `GET /api/v1/media/presigned-view?s3Key=...` — Returns short-lived S3 GET URL for Admin playback or Candidate viewing.

### 7.6 Grooming & NISM Submissions + Admin Verification
- `POST /api/v1/candidate/grooming/submit` — Submit uploaded `videoS3Key` for Admin review.
- `POST /api/v1/candidate/nism/submit` — Submit uploaded `screenshotS3Key` + exam metadata for Admin verification.
- `GET /api/v1/admin/reviews/grooming?status=PENDING` — Admin grooming queue.
- `PATCH /api/v1/admin/reviews/grooming/{id}` — Approve/Reject grooming video with score & remarks.
- `GET /api/v1/admin/reviews/nism?status=PENDING` — Admin NISM verification queue.
- `PATCH /api/v1/admin/reviews/nism/{id}` — Verify/Reject NISM result; on approval, triggers **Overall Score Calculation → Interview Ready → Certificate Generation**.

### 7.7 Certificates
- `GET /api/v1/candidate/certificate` — Fetch certificate metadata & signed PDF download URL.
- `GET /api/v1/public/certificates/verify/{certificateCode}` — Public verification endpoint (linked via QR code on the PDF) to confirm authenticity for hiring banks.

---

## 8. Overall Scoring Engine & Certificate Rules

### 8.1 Weighted Overall Score Formula
When all 6 stages are completed and verified, the Spring Boot `ScoringService` computes the candidate's overall score (configurable per bank in the Admin panel):

$$\text{Overall Score} = (0.25 \times S_{\text{assessment}}) + (0.30 \times S_{\text{mock}}) + (0.20 \times S_{\text{grooming}}) + (0.25 \times S_{\text{nism}})$$

- **Bank Assessment ($S_{\text{assessment}}$):** Best passing attempt percentage (Weight: 25%)
- **AI Mock Interview ($S_{\text{mock}}$):** Communication + Banking Domain + Confidence composite score (Weight: 30%)
- **Grooming Evaluation ($S_{\text{grooming}}$):** Admin rubric score out of 100 (Weight: 20%)
- **NISM Exam ($S_{\text{nism}}$):** Verified NISM exam percentage (Weight: 25%)

### 8.2 Interview Ready & Certificate Generation
- **Condition:** All mandatory stages = `PASSED/APPROVED` AND `Overall Score >= 70%`.
- **Automated Actions:**
  1. Candidate `readiness_status` flips to `INTERVIEW_READY`.
  2. Unique certificate code generated (e.g., `FIC-HDFC-2026-00482`).
  3. PDF certificate generated with Candidate Name, Target Bank Track, Overall Score, Issue Date, Authorized Signatory, and a scannable QR code pointing to `/verify/FIC-HDFC-2026-00482`.
  4. PDF uploaded to AWS S3 (`certificates/{candidateId}/{code}.pdf`) and made immediately downloadable in the Flutter app.

---

## 9. AWS S3 Storage & Media Pipeline

Never route large video uploads through the Spring Boot server memory. Use **Direct-to-S3 Presigned URLs**:

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant API as Spring Boot Backend
    participant S3 as AWS S3 (Private Bucket)

    App->>API: POST /api/v1/media/presigned-upload (type=GROOMING_VIDEO, size, mime)
    API->>API: Validate stage access, file type (mp4/mov), max size (e.g. 100MB)
    API->>S3: Generate 10-min Presigned PUT URL
    API-->>App: Return uploadUrl + s3Key
    App->>S3: HTTP PUT (Direct video upload with progress indicator)
    S3-->>App: 200 OK
    App->>API: POST /api/v1/candidate/grooming/submit (s3Key)
    API->>API: Verify object exists in S3 & queue for Admin Review
```

**Bucket Folder Convention:**
- `banks/{bankId}/materials/` — Bank prep & NISM PDFs/videos
- `candidates/{candidateId}/grooming/` — Dress-code verification videos
- `candidates/{candidateId}/nism/` — NISM scorecard screenshots
- `candidates/{candidateId}/interviews/` — Mock interview audio clips
- `certificates/{candidateId}/` — Generated FIC completion PDFs

---

## 10. AI Mock Interview Architecture (Ollama Local AI — Phase 2)

### 10.1 How It Works
1. **Prompt Engine:** Spring Boot constructs a bank-specific system prompt (e.g., *"You are a senior HR & Retail Banking interviewer for HDFC Bank..."*) incorporating the candidate's Self-Introduction.
2. **Speech-to-Text (Optional Voice Mode):** Candidate's recorded audio is transcribed locally using **Faster-Whisper**.
3. **LLM Evaluation via Ollama:** Spring Boot calls Ollama's local REST API (`POST http://<ai-server>:11434/api/chat`) using a quantized open-weight model (e.g., `llama3.1:8b` or `mistral:7b`).
4. **Structured JSON Output:** Ollama is prompted to return strict JSON containing `communicationScore`, `bankingKnowledgeScore`, `confidenceScore`, `strengths`, `improvements`, and `passRecommendation`.

### 10.2 Hardware & Cost Considerations (Local AI vs Cloud)
Running Ollama has **zero per-token API fees**, but requires dedicated server hardware:

| Deployment Tier | Recommended Specs | Concurrency | Best For |
| :--- | :--- | :--- | :--- |
| **Dev / Pilot** | 16 GB RAM, 8-core CPU (or RTX 3060 12GB GPU) | 1–2 simultaneous interviews | Internal testing & small batches (<50 candidates/day) |
| **Production (Small-Mid)** | 32 GB RAM, NVIDIA RTX 4090 / L4 (24GB VRAM) | 5–15 simultaneous interviews | Active recruitment batches (100–500 candidates/day) |
| **Production (High Scale)** | Dedicated GPU server + RabbitMQ async queue | 50+ queued evaluations | Enterprise multi-bank scale |

> **Architectural Tip:** Put the interview evaluation behind a Java interface (`InterviewEvaluationProvider`) so **Phase 1** uses a structured rule/trainer-assisted evaluator and **Phase 2** plugs in `OllamaInterviewEvaluationProvider` without changing any mobile or admin UI contracts.

---

## 11. Security & Production Readiness Checklist

- **Authentication:** Short-lived JWT Access Tokens (15–30 min) + HTTP-only / Secure-Storage Refresh Tokens; BCrypt password hashing.
- **Authorization:** Strict RBAC (`@PreAuthorize`) ensuring candidates can only access their own records and cannot bypass locked stages via direct API calls (server-side stage validation on every endpoint).
- **S3 Security:** Block all public bucket access; serve files exclusively through time-limited Presigned URLs (5–15 minutes).
- **Assessment Integrity:** Server-side timer enforcement, randomized question/option ordering, and configurable retry limits.
- **Audit Logging:** Log all Admin actions (candidate creation, grooming approvals/rejections, NISM verifications, score overrides).

---

## 12. Phased Implementation Roadmap

### Phase 1: Core Platform MVP (Recommended First Milestone)
1. **Backend Foundation (Spring Boot + PostgreSQL):** Auth/JWT, Bank CRUD, Candidate Onboarding, Stage State Machine, Flyway DB migrations.
2. **Learning & Assessment Engine:** Day 1–2 module tracking, timed MCQ assessment API, pass/fail + retry logic.
3. **AWS S3 Media Integration:** Presigned upload/view URLs for grooming videos and NISM screenshots.
4. **Admin Website (React.js):** Dashboard, Bank & Content management, Candidate onboarding, Grooming video review player, NISM verification queue.
5. **Candidate Mobile App (Flutter):** Login, Stage-locked roadmap, Bank prep viewer, Assessment UI, Self-Intro studio, Phase-1 Mock Interview, Grooming video uploader, NISM uploader, Certificate viewer.
6. **Scoring & Certificate Engine:** Automated Overall Score calculation, `INTERVIEW_READY` promotion, PDF + QR certificate generation.

### Phase 2: Local AI Integration (Ollama)
1. Provision local GPU server with Ollama (`llama3.1:8b`) + Whisper STT.
2. Implement `OllamaInterviewEvaluationProvider` in Spring Boot with async job queue (so candidate requests never time out).
3. Add voice-based interactive mock interview mode and detailed AI feedback cards in Flutter & Admin Portal.

### Phase 3: Enterprise Recruitment Scale
1. **Bank Recruiter Portal:** Read-only login for partner banks (e.g., HDFC HR) to browse `INTERVIEW_READY` candidates, watch approved grooming videos, and shortlist directly.
2. **Notifications:** Automated WhatsApp / SMS / Firebase Push notifications for credential delivery, stage unlocks, and review outcomes.
3. **DevOps:** Dockerized services, CI/CD pipelines, automated PostgreSQL backups, and monitoring (Prometheus + Grafana).

---

## 13. Suggested Workspace / Repository Structure

```text
fic-banking-training/
├── backend-spring/                 # Java 21 + Spring Boot 3 REST API
│   ├── src/main/java/com/fic/
│   │   ├── auth/                   # JWT, SecurityConfig, Login
│   │   ├── bank/                   # Banks & Training Modules
│   │   ├── candidate/              # Profile, Stage State Machine
│   │   ├── assessment/             # Questions, Attempts, Grading
│   │   ├── interview/              # Self-Intro & Mock Interview (Ollama adapter)
│   │   ├── submission/             # Grooming & NISM Review Workflows
│   │   ├── media/                  # AWS S3 Presigned URL Service
│   │   ├── scoring/                # Overall Score & Readiness Calculator
│   │   └── certificate/            # PDF & QR Verification Service
│   └── src/main/resources/db/migration/  # Flyway SQL migrations
├── admin-web-react/                # React.js + TypeScript + Tailwind Admin Portal
│   └── src/
│       ├── pages/                  # Dashboard, Banks, Candidates, Reviews, Analytics
│       ├── components/             # VideoReviewModal, StageBadge, DataTables
│       └── services/               # Axios API clients
└── candidate-app-flutter/          # Flutter Mobile App (Current Workspace)
    └── lib/
        ├── core/                   # API client (Dio), Secure Storage, Theme
        └── features/
            ├── auth/               # Login screen
            ├── roadmap/            # Stage-gated home dashboard
            ├── bank_prep/          # Day 1-2 study modules
            ├── assessment/         # Timed MCQ test + retry flow
            ├── self_intro/         # Script builder & practice
            ├── mock_interview/     # AI Mock Interview flow
            ├── grooming/           # Dress code guide & S3 video upload
            ├── nism/               # Study materials & result upload
            └── certificate/        # Overall score & PDF download
```
