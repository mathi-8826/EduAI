# Career Ace AI — Project Documentation

Career Ace AI (in-app branding: **EduAI**) is a web platform that helps students prepare for campus placements through VQR aptitude tests and AI mock interviews. This document describes the **implemented** system only. Items that exist as unused schema or suggested hardening are labelled **Recommended**.

---

# 1. Functional Requirements

## 1.1 Email authentication (Supabase)

| Capability | Status |
| ---------- | ------ |
| Email + password sign-up and sign-in | **Implemented** |
| Sign-up metadata: full name, college, department, year | **Implemented** (stored on `profiles` via `handle_new_user`) |
| Session persistence and sign-out | **Implemented** |
| Route guard: unauthenticated users redirected to `/auth` | **Implemented** (`/_authenticated`) |
| Social / Google login & Magic-link / OTP | Removed (Email + Password only) |

## 1.2 Student Dashboard

| Capability | Status |
| ---------- | ------ |
| Welcome message with student name | **Implemented** |
| Daily motivation text and practice streak | **Implemented** (streak from VQR dates) |
| Shortcuts to VQR and AI Interview | **Implemented** |
| Recent VQR attempts with scores | **Implemented** |
| Score-trend chart (VQR) | **Implemented** (Recharts) |
| Profile (name, college, department, year, LinkedIn, avatar) | **Implemented** |
| AI Interview sessions in dashboard “Recent Tests” | **Not implemented** (sessions are stored; no dashboard list) |

## 1.3 VQR Test

| Capability | Status |
| ---------- | ------ |
| Categories: Quantitative, Reasoning, Verbal | **Implemented** |
| Topic lists per category and difficulty Easy / Medium / Hard | **Implemented** |
| Gemini-generated MCQs (target 10; accepts ≥ 5 valid) | **Implemented** |
| Timed attempt, shuffle, flag, auto-submit | **Implemented** |
| Client-side scoring; result page with score, accuracy, breakdown | **Implemented** |
| Results stored in `vqr_results` | **Implemented** |

## 1.4 AI Interview

| Capability | Status |
| ---------- | ------ |
| Technical Interview with required role selection | **Implemented** (11 predefined roles) |
| Medium/Hard open-ended questions only | **Implemented** (`difficulty` stored as `medium-hard`) |
| Exactly 4 technical questions | **Implemented** |
| HR Interview with no role selection | **Implemented** |
| Exactly 4 HR questions | **Implemented** |
| Text answers | **Implemented** |
| Voice-to-text (browser Speech Recognition API) | **Implemented** |
| Per-answer Gemini evaluation (quality, communication, technical, confidence) | **Implemented** |
| Final strengths and improvement areas | **Implemented** (`ai_interview_feedback`) |

## 1.5 Student test / interview history

| Data | Where shown | Storage |
| ---- | ----------- | ------- |
| VQR results | Dashboard recent list + `/vqr/result/$resultId` | `vqr_results` |
| AI interviews | During the session / result screen | `ai_interviews` and related tables |

**Recommended:** A dashboard (or dedicated) list of past AI interview sessions.

## 1.6 Admin functionality

**Implemented** (`/admin` and server functions):

- Admin sign-in (Supabase Auth email/password; server and client require valid `admin_profiles` record with `role = 'admin'` and `is_active = true`)
- List students with VQR test counts and average scores
- Reset a student’s `vqr_results` and `ai_feedback`
- Delete a student account (cannot delete self or another admin)

**Recommended:** Include AI interview tables in admin reset; avoid relying on a hardcoded client email as the only UI gate (server `assertAdmin` is the real control).

---

# 2. Non-Functional Requirements

| Area | Implemented behaviour | Recommended |
| ---- | --------------------- | ----------- |
| **Security** | Auth, RLS, CSRF on server functions, JWT on server functions, secrets on the server | Do not expose VQR answers to all clients |
| **Performance** | Server-side AI generation | Cache or reuse generated tests if load grows |
| **Scalability** | Stateless UI + Supabase; AI calls on the app server | Dedicated worker/queue for Gemini if needed |
| **Reliability** | Gemini retries on 429/5xx; VQR generation retries; SSR/error pages | Circuit breaker / user-facing retry for long AI calls |
| **Availability** | Single app + Supabase | Health checks; fallback if Gemini is down |
| **Maintainability** | Feature folders, TanStack server functions, typed Supabase schema, organized `database/` & `storage/` SQL scripts | Document env vars |
| **Usability** | Responsive UI (Tailwind + shadcn/ui), toasts, timers | Interview history UX |
| **Data privacy** | Per-user RLS; avatars in private storage with signed URLs | Data-retention / export policy |
| **API key protection** | `GEMINI_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY` used only in server modules / env | Rotate keys; never ship service role to the client (already not imported from routes) |
| **Error handling** | Server-function throws, UI toasts, global SSR HTML error page | Structured error codes for AI vs DB failures |
| **AI timeout / retry** | Exponential backoff + jitter; VQR HTTP retry up to 4, generation up to 3; Interview HTTP retry up to 4 | Explicit HTTP timeout on Gemini SDK calls (not configured separately) |

---

# 3. System Design

```text
User
 ↓
React / TanStack Start Frontend
 ↓
Authentication + CSRF
 ↓
TanStack Server Functions
 ↓
 ┌──────────────────────┬──────────────────────┐
 │ VQR Aptitude         │ AI Interview         │
 └──────────────────────┴──────────────────────┘
           ↓                      ↓
         Gemini                 Gemini
           └──────────┬───────────┘
                      ↓
                   Supabase
```

| Component | Role |
| --------- | ---- |
| **React / TanStack Start UI** | File-based routes, student and admin screens. Client uses the Supabase JS client for auth, profiles, and VQR attempts. |
| **Authentication + CSRF** | Browser session (Supabase JWT) is attached to server-function calls. CSRF middleware applies to server functions. |
| **TanStack Server Functions** | Authenticated RPC for Gemini generation, AI interview lifecycle, and admin operations. |
| **VQR** | Generates MCQs with Gemini, persists `vqr_tests` / `vqr_questions`; the client times and scores the attempt. |
| **AI Interview** | Generates 4 questions, evaluates answers, and writes a final summary via Gemini. |
| **Gemini** | Google Generative AI (`@google/genai`); keys only on the server. |
| **Supabase** | Auth (`auth.users`), PostgreSQL, Storage (`avatars`). |

```mermaid
flowchart LR
  U[Student] --> FE[TanStack Start UI]
  FE --> Auth[Supabase Auth + CSRF]
  Auth --> SF[Server Functions]
  SF --> VQR[VQR + Gemini]
  SF --> INT[Interview + Gemini]
  VQR --> DB[(Supabase PostgreSQL)]
  INT --> DB
  FE --> DB
```

---

# 4. Technology Stack

| Layer | Technology | Purpose |
| --------------- | ---------- | ------- |
| Frontend | React 19 | Student and admin user interfaces |
| Framework | TanStack Start, TanStack Router, Vite | SSR-capable app, file routes, server functions |
| Backend | TanStack server functions (Nitro / Vite server entry) | Authenticated generation, evaluation, admin APIs |
| AI | Google Gemini (`@google/genai`) | MCQs, interview Q&A, and feedback |
| Authentication | Supabase Auth | Email + password sessions only |
| Database | Supabase PostgreSQL | Profiles, VQR tests/results, interviews, streaks/badges |
| Storage | Supabase Storage (`avatars`) | Private profile photos |
| Styling/UI | Tailwind CSS 4, shadcn/ui (Radix), Lucide, Sonner | Layout, components, icons, toasts |
| Charts | Recharts | Dashboard score trends |
| Development | TypeScript, ESLint, Prettier | Typed source and lint/format |

TanStack Query is registered on the router `QueryClient` but is not used for feature data fetching in application code. Zod is a dependency and is not used in `src`.

---

# 5. Database Schema

Source of truth: `database/`, `storage/`, and `src/integrations/supabase/types.ts`. Enums: `app_role` (`admin`, `user`); `vqr_category`; `difficulty`.

## 5.1 Users / student data

### `profiles`

**Purpose:** Student profile linked 1:1 with `auth.users`.

| Column | Notes |
| ------ | ----- |
| `id` | **PK**, FK → `auth.users(id)` ON DELETE CASCADE |
| `full_name`, `college`, `department`, `year`, `email` | Text |
| `linkedin_url`, `avatar_url` | Text (avatar is a storage path) |
| `created_at`, `updated_at` | Timestamps |

**Relationships:** One profile per auth user. Created by trigger `on_auth_user_created` → `handle_new_user()`.

### `user_roles`

**Purpose:** Application roles.

| Column | Notes |
| ------ | ----- |
| `id` | **PK** (uuid) |
| `user_id` | FK → `auth.users(id)` ON DELETE CASCADE |
| `role` | `app_role`; UNIQUE (`user_id`, `role`) |

New users receive `role = 'user'`. Function `has_role(_user_id, _role)` exists (SECURITY DEFINER); execute was later restricted to `service_role`.

### `auth.users` (Supabase)

Not a public table. Referenced by FKs. Email + password users live here.

---

## 5.2 VQR

### `vqr_tests`

**Purpose:** One aptitude test (seeded or AI-generated).

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `title`, `topic` | Text |
| `category` | `vqr_category` |
| `difficulty` | `difficulty` |
| `duration_minutes` | Default 30; AI tests use 15 (easy/medium) or 20 (hard) |
| `created_at` | Timestamp |

**FK:** none. **Relationships:** 1 → N `vqr_questions`, 1 → N `vqr_results`.

### `vqr_questions`

**Purpose:** Four-option MCQs.

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `test_id` | **FK** → `vqr_tests(id)` ON DELETE CASCADE |
| `question`, `option_a`–`option_d` | Text |
| `correct_answer` | `'a'` \| `'b'` \| `'c'` \| `'d'` |
| `topic`, `difficulty`, `explanation` | |

### `vqr_results`

**Purpose:** One student’s scored attempt.

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `user_id` | FK → `auth.users(id)` ON DELETE CASCADE |
| `test_id` | **FK** → `vqr_tests(id)` ON DELETE CASCADE |
| `score`, `total`, `accuracy`, `time_taken_seconds` | |
| `answers_json`, `topic_breakdown` | jsonb |
| `created_at` | |

---

## 5.3 AI Interview

### `ai_interviews`

**Purpose:** One mock interview session.

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `user_id` | FK → `auth.users(id)` ON DELETE CASCADE |
| `interview_type` | `'technical'` \| `'hr'` |
| `role` | Nullable (null for HR) |
| `difficulty` | Default `'medium-hard'` |
| `total_questions` | Default 4 |
| `completed_questions`, `status` | `in_progress` / `completed` / `abandoned` |
| `overall_feedback`, `created_at`, `completed_at` | |

### `ai_interview_questions`

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `interview_id` | **FK** → `ai_interviews(id)` ON DELETE CASCADE |
| `question_number`, `question`, `category` | UNIQUE (`interview_id`, `question_number`) |
| `created_at` | |

### `ai_interview_answers`

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `interview_id` | **FK** → `ai_interviews(id)` ON DELETE CASCADE |
| `question_id` | **FK** → `ai_interview_questions(id)` ON DELETE CASCADE |
| `user_id` | FK → `auth.users(id)` ON DELETE CASCADE |
| `answer_text`, `input_method` | `'text'` \| `'voice'` |
| Feedback fields + `answer_quality` | |
| UNIQUE (`interview_id`, `question_id`) | |

### `ai_interview_feedback`

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `interview_id` | **FK** → `ai_interviews(id)` ON DELETE CASCADE, UNIQUE |
| `strengths`, `improvements` | `text[]` |
| Communication / technical / confidence / personality / cultural-fit / `final_summary` | |

---

## 5.5 Other

### `ai_feedback`

| Column | Notes |
| ------ | ----- |
| `id` | **PK** |
| `user_id` | FK → `auth.users(id)` ON DELETE CASCADE |
| `test_type`, `feedback` | |
| `strengths`, `weaknesses`, `recommendations` | jsonb |
| `created_at` | |

**Purpose in schema:** generic AI feedback rows. **Application writes:** none found. Admin reset **deletes** this table for a student. Treat as unused / leftover.

### Storage: `avatars`

Not a SQL table. RLS on `storage.objects`: users may CRUD objects whose first folder name is their `auth.uid()`.

```mermaid
erDiagram
  auth_users ||--|| profiles : "id"
  auth_users ||--o{ user_roles : user_id
  auth_users ||--o{ vqr_results : user_id
  auth_users ||--o{ ai_interviews : user_id
  vqr_tests ||--o{ vqr_questions : test_id
  vqr_tests ||--o{ vqr_results : test_id
  ai_interviews ||--o{ ai_interview_questions : interview_id
  ai_interviews ||--o{ ai_interview_answers : interview_id
  ai_interviews ||--o| ai_interview_feedback : interview_id
  ai_interview_questions ||--o{ ai_interview_answers : question_id
```

---

# 6. Database Security

## 6.1 Implemented

### Supabase Authentication

Sessions use the publishable key and the user’s JWT. Authenticated layouts call `supabase.auth.getUser()`. Sign-up inserts `auth.users`; the trigger creates `profiles` and a `user` role.

### Row Level Security (RLS)

RLS is enabled on the public tables below. Policies are ownership- or “authenticated read” based.

| Table | Policies (implemented) |
| ----- | ---------------------- |
| `profiles` | SELECT / INSERT / UPDATE own row (`auth.uid() = id`) |
| `user_roles` | SELECT own rows |
| `vqr_tests` | SELECT for all authenticated |
| `vqr_questions` | SELECT for all authenticated |
| `vqr_results` | ALL for own `user_id` |
| `ai_feedback` | ALL for own `user_id` |
| `ai_interviews` | SELECT / INSERT / UPDATE / DELETE own `user_id` |
| `ai_interview_questions` | SELECT / INSERT if parent interview belongs to user |
| `ai_interview_answers` | SELECT / INSERT / UPDATE own `user_id` |
| `ai_interview_feedback` | SELECT / INSERT if parent interview belongs to user |
| `storage.objects` (avatars) | CRUD when folder is `auth.uid()` |

### User ownership checks

- Client inserts (`vqr_results`) set `user_id` from the current session; RLS `WITH CHECK (auth.uid() = user_id)` rejects another student’s id.
- Interview server functions load rows with `.eq("user_id", userId)` from the verified JWT (`context.userId`).
- Dashboard queries `profiles` / `vqr_results` without a foreign user id.

### Server-side database access

`supabaseAdmin` uses `SUPABASE_SERVICE_ROLE_KEY` and **bypasses RLS**. It is constructed only in `client.server.ts` and loaded inside server handlers (dynamic import from `*.functions.ts` so the key is not bundled for the browser).

### Service-role key protection

- Stored in server environment (`process.env.SUPABASE_SERVICE_ROLE_KEY`).
- Comments in code require it never be used from client modules.
- Browser client uses `VITE_SUPABASE_PUBLISHABLE_KEY` / `SUPABASE_PUBLISHABLE_KEY` only.

### API key protection

- `GEMINI_API_KEY` is read in `*.server.ts` modules only.
- Generation and evaluation run on the server, not in the browser.

### CSRF protection

`createCsrfMiddleware` in `src/start.ts` is applied to requests where `handlerType === "serverFn"`.

### Server-function authentication

- Global function middleware `attachSupabaseAuth` adds `Authorization: Bearer <access_token>`.
- Protected functions use `requireSupabaseAuth`: requires a Bearer JWT, validates claims via `getClaims`, and sets `userId`.
- Admin functions call `assertAdmin` (row in `user_roles` with `role = 'admin'`).

### Protection against another student’s results

| Path | Mechanism |
| ---- | --------- |
| Direct table read of `vqr_results` | RLS own-row |
| AI interview fetch/submit/complete | JWT `userId` filter + (for browser) RLS |
| Admin student list / delete / reset | Authenticated server function + `assertAdmin` |

## 6.2 Recommended

- **VQR answer leakage:** any authenticated user can `SELECT` all `vqr_questions`, including `correct_answer`. Scoring is done in the browser. Restrict question reads or hide answers until after submit; score on the server.
- **Service-role blast radius:** admin client bypasses RLS; keep all service-role usage behind authz checks (already true for admin and interview handlers).
- **Admin reset:** does not delete `ai_interviews` (and child rows).
- **Client-writable results:** a student can insert arbitrary `vqr_results` for themselves. Server-side scoring would prevent inflated scores.
- **Gemini timeouts:** retries exist; add an explicit request timeout.

---

# 7. Complete Architecture

```text
                         ┌──────────────┐
                         │    Student   │
                         └──────┬───────┘
                                │
                                ▼
                    ┌─────────────────────┐
                    │ React / TanStack UI │
                    └──────────┬──────────┘
                               │
                    ┌──────────▼──────────┐
                    │ Auth + CSRF Layer   │
                    └──────────┬──────────┘
                               │
                    ┌──────────▼──────────┐
                    │ Server Functions     │
                    └──────────┬──────────┘
                               │
             ┌──────────────────────┬──────────────────────┐
             ▼                      ▼                      
        ┌─────────┐          ┌────────────┐
        │   VQR   │          │AI Interview│
        └────┬────┘          └──────┬─────┘
             │                      │
             ▼                      ▼
          Gemini                  Gemini
             │                      │
             └──────────┬───────────┘
                        ▼
                 ┌────────────┐
                 │  Supabase  │
                 │ PostgreSQL │
                 └────────────┘
```

Admin users use the same stack (`/admin` → `listStudents` / `resetStudentProgress` / `deleteStudent`).

## 7.1 User authentication

1. Student opens `/auth` and signs up or signs in with email and password.
2. Supabase Auth creates/validates `auth.users` and a session (JWT in localStorage).
3. On first sign-up, `handle_new_user` inserts `profiles` and `user_roles` (`user`).
4. Routes under `/_authenticated` run `getUser()`; missing session redirects to `/auth`.
5. Server functions receive the Bearer token, validate claims, and obtain `userId`.

## 7.2 VQR test generation and submission

1. Student selects category, topic, and difficulty on `/vqr`.
2. `generateVqrTest` (auth + CSRF) calls Gemini, then `supabaseAdmin` inserts `vqr_tests` and `vqr_questions`.
3. UI loads the test and questions from Supabase (authenticated client).
4. Timer runs; answers stay in React state. On submit (or timeout), the client computes score and inserts `vqr_results` (RLS: own `user_id`).
5. User is sent to `/vqr/result/$resultId`, which loads that result (own row only).

## 7.3 AI Interview question generation

1. Technical: student picks a role → `createTechnicalInterview` → Gemini (4 medium–hard questions) → insert `ai_interviews` + `ai_interview_questions`.
2. HR: no role → `createHrInterview` → four HR questions stored the same way.
3. Session is bound to `user_id` from the JWT.

## 7.5 AI Interview answer evaluation

1. Student answers by text and/or voice-to-text (`input_method` stored).
2. `submitInterviewAnswer` verifies interview ownership, loads the question, and calls Gemini (technical vs HR evaluator).
3. Result is upserted into `ai_interview_answers`; `completed_questions` is updated.
4. After four answers, `completeInterview` synthesizes a summary, upserts `ai_interview_feedback`, and sets status `completed`.

## 7.6 Result storage and retrieval

| Feature | Write | Read |
| ------- | ----- | ---- |
| VQR | Client insert `vqr_results` | Client by `id` + RLS; dashboard lists own rows |
| Interview | Server inserts/updates interview tables | `getInterviewDetails` filtered by `user_id`; RLS for direct access |
| Admin | Service role aggregates / deletes | After `assertAdmin` only |

```mermaid
sequenceDiagram
  participant S as Student
  participant UI as TanStack UI
  participant Auth as Supabase Auth
  participant SF as Server Function
  participant G as Gemini
  participant DB as PostgreSQL

  S->>UI: Sign in
  UI->>Auth: email + password
  Auth-->>UI: JWT session
  S->>UI: Start VQR / AI Interview
  UI->>SF: serverFn + Bearer + CSRF
  SF->>G: generate or evaluate
  G-->>SF: JSON
  SF->>DB: persist via service role
  UI->>DB: own rows via RLS (dashboard, VQR submit)
  DB-->>UI: history and results
```

---

*Document version: aligned with the repository as of August 2026. Do not treat unused tables or Recommended items as delivered features.*
