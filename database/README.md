# Database Setup & Schema (`database/`)

This folder contains all SQL setup scripts to recreate the Career Ace AI (EduAI) Supabase database from scratch.

## Files

| File | Purpose |
| --- | --- |
| `01_enums_and_profiles.sql` | Enums (`app_role`, `vqr_category`, `difficulty`), `profiles`, `user_roles`, `admin_profiles`, `has_role()`, `handle_new_user()` signup trigger, `updated_at` trigger, and RLS policies. |
| `02_vqr_tables_and_seed.sql` | `vqr_tests`, `vqr_questions`, `vqr_results`, indexes, RLS policies, and starter VQR seed data. |
| `03_ai_interview_and_feedback.sql` | `ai_interviews`, `ai_interview_questions`, `ai_interview_answers`, `ai_interview_feedback`, `ai_feedback`, indexes, and RLS policies. |
| `04_streaks_and_badges.sql` | `login_streaks`, `badges`, `user_badges`, RLS policies, and badge tier seed data. |
| `full_setup.sql` | Combined script containing `01` through `04` in order for single-shot execution. |

## Recreating the Database from Scratch

1. Create a new Supabase project (or open your reset project) and go to **SQL Editor**.
2. Run `full_setup.sql` (or run `01_enums_and_profiles.sql` through `04_streaks_and_badges.sql` in order).
3. Configure **Authentication -> Providers -> Email**:
   - Keep **Email + Password** enabled.
   - Disable Google OAuth, magic links, and OTP sign-ins.
4. Set up Storage by running `../storage/01_avatars_bucket_and_policies.sql`.
5. Update your `.env` file with the new `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and `GEMINI_API_KEY`.

## Creating an Admin User

1. Sign up a user via `/auth` (or create one in **Authentication -> Users**).
2. Insert their `auth.users.id` into `public.admin_profiles`:

```sql
INSERT INTO public.admin_profiles (id, email, full_name, role, is_active)
VALUES ('<AUTH_USER_UUID>', 'admin@example.com', 'Platform Admin', 'admin', true)
ON CONFLICT (id) DO UPDATE
SET role = 'admin', is_active = true;
```
