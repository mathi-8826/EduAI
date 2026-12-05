# Career Ace AI (EduAI)

AI-powered placement preparation platform built with TanStack Start, React 19, Tailwind CSS, shadcn/ui, Supabase, and Google Gemini.

## Core Features

- **Authentication (Email + Password only)**: Student and Admin sign-in/sign-up powered by Supabase Auth.
- **Dashboard**: Practice streak tracking, recent VQR test history, and Recharts score trends.
- **VQR Aptitude Tests**: AI-generated and seeded MCQs across Quantitative Aptitude, Logical Reasoning, and Verbal Ability with timed tests and topic-wise analytics.
- **AI Interview Preparation**: Technical (role-specific) and HR mock interviews with text/voice-to-text input, per-answer AI evaluation, and final summary feedback.
- **Profile & Badges**: Student profile management with private avatar storage (`avatars` bucket) and daily login streak badges.
- **Admin Console**: Student management, progress reset, and account deletion (`/admin`).

## Project Structure

- `src/routes/` — TanStack Start file-based routes (`__root.tsx`, `index.tsx`, `auth.tsx`, `admin.tsx`, `_authenticated/*`)
- `src/features/ai-interview/` — AI Interview components, server functions, and types
- `src/lib/` — Server functions and utilities (`vqr.functions.ts`, `vqr-ai.server.ts`, `admin.functions.ts`)
- `src/integrations/supabase/` — Supabase browser/server clients, auth middleware, and database types
- `database/` — Modular SQL setup scripts (`01`–`04`) and `full_setup.sql` to recreate the Supabase database from scratch
- `storage/` — Supabase Storage bucket configuration and RLS policies (`01_avatars_bucket_and_policies.sql`)

## Getting Started

1. **Install dependencies**

   ```sh
   npm install
   ```

2. **Configure environment variables**

   Copy `.env.example` to `.env` and set your Supabase and Gemini keys (`VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY`).

3. **Set up Supabase Database & Storage**

   - Run `database/full_setup.sql` (or `database/01_*.sql` through `04_*.sql` in order) in the Supabase SQL Editor. See [database/README.md](database/README.md).
   - Run `storage/01_avatars_bucket_and_policies.sql` in the Supabase SQL Editor. See [storage/README.md](storage/README.md).
   - In Supabase **Authentication -> Providers -> Email**, keep **Email + Password** enabled and disable Google OAuth, magic links, and OTP.

4. **Run the development server**

   ```sh
   npm run dev
   ```
