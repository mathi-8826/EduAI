-- =============================================================================
-- full_setup.sql
-- Complete, from-scratch Supabase database setup for Career Ace AI (EduAI).
-- Run this script in the Supabase SQL Editor to recreate all tables, enums,
-- triggers, indexes, RLS policies, and seed data, OR run 01 through 04 in order.
-- Storage bucket setup is in ../storage/01_avatars_bucket_and_policies.sql.
-- =============================================================================

-- ============ 1. ENUMS & HELPER FUNCTIONS ============
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'app_role') THEN
    CREATE TYPE public.app_role AS ENUM ('admin', 'user');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'vqr_category') THEN
    CREATE TYPE public.vqr_category AS ENUM ('quantitative', 'reasoning', 'verbal');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'difficulty') THEN
    CREATE TYPE public.difficulty AS ENUM ('easy', 'medium', 'hard');
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ============ 2. PROFILES, ROLES, & ADMIN PROFILES ============
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL DEFAULT '',
  college text NOT NULL DEFAULT '',
  department text NOT NULL DEFAULT '',
  year text NOT NULL DEFAULT '',
  email text NOT NULL DEFAULT '',
  linkedin_url text NOT NULL DEFAULT '',
  avatar_url text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profiles_created_at ON public.profiles (created_at DESC);

DROP TRIGGER IF EXISTS set_profiles_updated_at ON public.profiles;
CREATE TRIGGER set_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own" ON public.profiles
  FOR SELECT TO authenticated USING (auth.uid() = id);

DROP POLICY IF EXISTS "profiles_insert_own" ON public.profiles;
CREATE POLICY "profiles_insert_own" ON public.profiles
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

CREATE TABLE IF NOT EXISTS public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL,
  UNIQUE (user_id, role)
);

CREATE INDEX IF NOT EXISTS idx_user_roles_user_id ON public.user_roles (user_id);

GRANT SELECT ON public.user_roles TO authenticated;
GRANT ALL ON public.user_roles TO service_role;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "user_roles_select_own" ON public.user_roles;
CREATE POLICY "user_roles_select_own" ON public.user_roles
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role
  );
$$;

REVOKE EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO service_role;

CREATE TABLE IF NOT EXISTS public.admin_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL DEFAULT '',
  full_name text NOT NULL DEFAULT '',
  role text NOT NULL DEFAULT 'admin' CHECK (role IN ('admin')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.admin_profiles TO authenticated;
GRANT ALL ON public.admin_profiles TO service_role;
ALTER TABLE public.admin_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "admin_profiles_select_own" ON public.admin_profiles;
CREATE POLICY "admin_profiles_select_own" ON public.admin_profiles
  FOR SELECT TO authenticated USING (auth.uid() = id);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, college, department, year, email)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'college', ''),
    COALESCE(NEW.raw_user_meta_data->>'department', ''),
    COALESCE(NEW.raw_user_meta_data->>'year', ''),
    COALESCE(NEW.email, '')
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role)
  VALUES (NEW.id, 'user')
  ON CONFLICT (user_id, role) DO NOTHING;

  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============ 3. VQR TESTS, QUESTIONS, & RESULTS ============
CREATE TABLE IF NOT EXISTS public.vqr_tests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  category public.vqr_category NOT NULL,
  topic text NOT NULL,
  difficulty public.difficulty NOT NULL DEFAULT 'medium',
  duration_minutes int NOT NULL DEFAULT 30,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_vqr_tests_category_difficulty ON public.vqr_tests (category, difficulty);

GRANT SELECT ON public.vqr_tests TO authenticated;
GRANT ALL ON public.vqr_tests TO service_role;
ALTER TABLE public.vqr_tests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "vqr_tests_read_all_auth" ON public.vqr_tests;
CREATE POLICY "vqr_tests_read_all_auth" ON public.vqr_tests
  FOR SELECT TO authenticated USING (true);

CREATE TABLE IF NOT EXISTS public.vqr_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  test_id uuid NOT NULL REFERENCES public.vqr_tests(id) ON DELETE CASCADE,
  question text NOT NULL,
  option_a text NOT NULL,
  option_b text NOT NULL,
  option_c text NOT NULL,
  option_d text NOT NULL,
  correct_answer text NOT NULL CHECK (correct_answer IN ('a', 'b', 'c', 'd')),
  topic text NOT NULL,
  difficulty public.difficulty NOT NULL DEFAULT 'medium',
  explanation text
);

CREATE INDEX IF NOT EXISTS idx_vqr_questions_test_id ON public.vqr_questions (test_id);

GRANT SELECT ON public.vqr_questions TO authenticated;
GRANT ALL ON public.vqr_questions TO service_role;
ALTER TABLE public.vqr_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "vqr_questions_read_all_auth" ON public.vqr_questions;
CREATE POLICY "vqr_questions_read_all_auth" ON public.vqr_questions
  FOR SELECT TO authenticated USING (true);

CREATE TABLE IF NOT EXISTS public.vqr_results (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  test_id uuid NOT NULL REFERENCES public.vqr_tests(id) ON DELETE CASCADE,
  score int NOT NULL,
  total int NOT NULL,
  accuracy numeric(5,2) NOT NULL,
  time_taken_seconds int NOT NULL,
  answers_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  topic_breakdown jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_vqr_results_user_id_created_at ON public.vqr_results (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_vqr_results_test_id ON public.vqr_results (test_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.vqr_results TO authenticated;
GRANT ALL ON public.vqr_results TO service_role;
ALTER TABLE public.vqr_results ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "vqr_results_own" ON public.vqr_results;
CREATE POLICY "vqr_results_own" ON public.vqr_results
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DO $$
DECLARE t_id uuid;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.vqr_tests LIMIT 1) THEN
    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Time & Work Basics', 'quantitative', 'Time & Work', 'medium')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, 'A can do a work in 10 days, B in 15 days. Together they finish in?', '6 days', '5 days', '7 days', '8 days', 'a', 'Time & Work', 'easy'),
      (t_id, 'If 8 men complete a job in 12 days, how many days for 16 men?', '6', '4', '8', '10', 'a', 'Time & Work', 'easy'),
      (t_id, 'A works twice as fast as B. Together 12 days. B alone?', '18', '24', '36', '30', 'c', 'Time & Work', 'medium'),
      (t_id, 'A finishes 1/3 of work in 5 days. Total days?', '15', '10', '12', '20', 'a', 'Time & Work', 'easy'),
      (t_id, 'Pipe A fills in 6h, B empties in 12h. Together fills in?', '12h', '8h', '10h', '6h', 'a', 'Time & Work', 'medium');

    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Percentages Sprint', 'quantitative', 'Percentages', 'easy')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, '25% of 240 is?', '60', '50', '70', '48', 'a', 'Percentages', 'easy'),
      (t_id, 'A number increased by 20% becomes 180. Number?', '150', '160', '140', '120', 'a', 'Percentages', 'easy'),
      (t_id, 'What % is 45 of 180?', '25%', '20%', '30%', '15%', 'a', 'Percentages', 'easy'),
      (t_id, 'Price rises 10% then falls 10%. Net change?', '-1%', '0%', '+1%', '-10%', 'a', 'Percentages', 'medium'),
      (t_id, 'If 30% of x = 45, x = ?', '150', '135', '120', '90', 'a', 'Percentages', 'easy');

    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Blood Relations', 'reasoning', 'Blood Relations', 'medium')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, 'A is B''s brother. C is A''s mother. D is C''s father. How is D to B?', 'Grandfather', 'Father', 'Uncle', 'Brother', 'a', 'Blood Relations', 'medium'),
      (t_id, 'Pointing to a man: "His son is my son''s uncle." Who is the man?', 'Father', 'Brother', 'Uncle', 'Grandfather', 'a', 'Blood Relations', 'medium'),
      (t_id, 'X is Y''s father. Y is Z''s mother. Z is X''s?', 'Grandchild', 'Son', 'Nephew', 'Cousin', 'a', 'Blood Relations', 'easy'),
      (t_id, 'Rita''s father''s only daughter is Rita. Rita has how many sisters?', '0', '1', '2', 'Unknown', 'a', 'Blood Relations', 'easy'),
      (t_id, 'A''s mother is sister of B''s father. Relation A to B?', 'Cousin', 'Nephew', 'Brother', 'Uncle', 'a', 'Blood Relations', 'medium');

    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Synonyms Warmup', 'verbal', 'Synonyms', 'easy')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, 'Synonym of ABUNDANT?', 'Plentiful', 'Scarce', 'Empty', 'Tiny', 'a', 'Synonyms', 'easy'),
      (t_id, 'Synonym of BENEVOLENT?', 'Kind', 'Cruel', 'Angry', 'Sad', 'a', 'Synonyms', 'easy'),
      (t_id, 'Synonym of CANDID?', 'Frank', 'Hidden', 'Fake', 'Dull', 'a', 'Synonyms', 'easy'),
      (t_id, 'Synonym of DILIGENT?', 'Hardworking', 'Lazy', 'Careless', 'Sleepy', 'a', 'Synonyms', 'easy'),
      (t_id, 'Synonym of EPHEMERAL?', 'Short-lived', 'Eternal', 'Solid', 'Loud', 'a', 'Synonyms', 'medium');
  END IF;
END $$;

-- ============ 4. AI INTERVIEWS & GENERAL AI FEEDBACK ============
CREATE TABLE IF NOT EXISTS public.ai_interviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  interview_type text NOT NULL CHECK (interview_type IN ('technical', 'hr')),
  role text,
  difficulty text NOT NULL DEFAULT 'medium-hard',
  total_questions integer NOT NULL DEFAULT 4,
  completed_questions integer NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'in_progress' CHECK (status IN ('in_progress', 'completed', 'abandoned')),
  overall_feedback text,
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz
);

CREATE INDEX IF NOT EXISTS idx_ai_interviews_user_id_created_at ON public.ai_interviews (user_id, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_interviews TO authenticated;
GRANT ALL ON public.ai_interviews TO service_role;
ALTER TABLE public.ai_interviews ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "user_interviews_select_own" ON public.ai_interviews;
CREATE POLICY "user_interviews_select_own" ON public.ai_interviews
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_interviews_insert_own" ON public.ai_interviews;
CREATE POLICY "user_interviews_insert_own" ON public.ai_interviews
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_interviews_update_own" ON public.ai_interviews;
CREATE POLICY "user_interviews_update_own" ON public.ai_interviews
  FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_interviews_delete_own" ON public.ai_interviews;
CREATE POLICY "user_interviews_delete_own" ON public.ai_interviews
  FOR DELETE TO authenticated USING (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.ai_interview_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  interview_id uuid NOT NULL REFERENCES public.ai_interviews(id) ON DELETE CASCADE,
  question_number integer NOT NULL,
  question text NOT NULL,
  category text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (interview_id, question_number)
);

CREATE INDEX IF NOT EXISTS idx_ai_interview_questions_interview_id ON public.ai_interview_questions (interview_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_interview_questions TO authenticated;
GRANT ALL ON public.ai_interview_questions TO service_role;
ALTER TABLE public.ai_interview_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "questions_select_own" ON public.ai_interview_questions;
CREATE POLICY "questions_select_own" ON public.ai_interview_questions
  FOR SELECT TO authenticated USING (
    EXISTS (
      SELECT 1 FROM public.ai_interviews
      WHERE id = ai_interview_questions.interview_id AND user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "questions_insert_own" ON public.ai_interview_questions;
CREATE POLICY "questions_insert_own" ON public.ai_interview_questions
  FOR INSERT TO authenticated WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.ai_interviews
      WHERE id = ai_interview_questions.interview_id AND user_id = auth.uid()
    )
  );

CREATE TABLE IF NOT EXISTS public.ai_interview_answers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  interview_id uuid NOT NULL REFERENCES public.ai_interviews(id) ON DELETE CASCADE,
  question_id uuid NOT NULL REFERENCES public.ai_interview_questions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  answer_text text NOT NULL,
  input_method text NOT NULL DEFAULT 'text' CHECK (input_method IN ('text', 'voice')),
  overall_feedback text,
  communication_feedback text,
  technical_feedback text,
  confidence_feedback text,
  answer_quality text CHECK (answer_quality IS NULL OR answer_quality IN ('poor', 'average', 'good', 'excellent')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (interview_id, question_id)
);

CREATE INDEX IF NOT EXISTS idx_ai_interview_answers_interview_id ON public.ai_interview_answers (interview_id);
CREATE INDEX IF NOT EXISTS idx_ai_interview_answers_user_id ON public.ai_interview_answers (user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_interview_answers TO authenticated;
GRANT ALL ON public.ai_interview_answers TO service_role;
ALTER TABLE public.ai_interview_answers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "answers_select_own" ON public.ai_interview_answers;
CREATE POLICY "answers_select_own" ON public.ai_interview_answers
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "answers_insert_own" ON public.ai_interview_answers;
CREATE POLICY "answers_insert_own" ON public.ai_interview_answers
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "answers_update_own" ON public.ai_interview_answers;
CREATE POLICY "answers_update_own" ON public.ai_interview_answers
  FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.ai_interview_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  interview_id uuid NOT NULL REFERENCES public.ai_interviews(id) ON DELETE CASCADE,
  strengths text[] NOT NULL DEFAULT '{}',
  improvements text[] NOT NULL DEFAULT '{}',
  communication_feedback text,
  technical_feedback text,
  confidence_feedback text,
  personality_feedback text,
  cultural_fit_feedback text,
  final_summary text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (interview_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_interview_feedback TO authenticated;
GRANT ALL ON public.ai_interview_feedback TO service_role;
ALTER TABLE public.ai_interview_feedback ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "feedback_select_own" ON public.ai_interview_feedback;
CREATE POLICY "feedback_select_own" ON public.ai_interview_feedback
  FOR SELECT TO authenticated USING (
    EXISTS (
      SELECT 1 FROM public.ai_interviews
      WHERE id = ai_interview_feedback.interview_id AND user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "feedback_insert_own" ON public.ai_interview_feedback;
CREATE POLICY "feedback_insert_own" ON public.ai_interview_feedback
  FOR INSERT TO authenticated WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.ai_interviews
      WHERE id = ai_interview_feedback.interview_id AND user_id = auth.uid()
    )
  );

CREATE TABLE IF NOT EXISTS public.ai_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  test_type text NOT NULL,
  feedback text NOT NULL,
  strengths jsonb NOT NULL DEFAULT '[]'::jsonb,
  weaknesses jsonb NOT NULL DEFAULT '[]'::jsonb,
  recommendations jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ai_feedback_user_id ON public.ai_feedback (user_id, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ai_feedback TO authenticated;
GRANT ALL ON public.ai_feedback TO service_role;
ALTER TABLE public.ai_feedback ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "ai_feedback_own" ON public.ai_feedback;
CREATE POLICY "ai_feedback_own" ON public.ai_feedback
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- ============ 5. STREAKS & BADGES ============
CREATE TABLE IF NOT EXISTS public.login_streaks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  current_streak int NOT NULL DEFAULT 1,
  longest_streak int NOT NULL DEFAULT 1,
  last_login_date date NOT NULL DEFAULT CURRENT_DATE,
  updated_at timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS set_login_streaks_updated_at ON public.login_streaks;
CREATE TRIGGER set_login_streaks_updated_at
  BEFORE UPDATE ON public.login_streaks
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

GRANT SELECT, INSERT, UPDATE, DELETE ON public.login_streaks TO authenticated;
GRANT ALL ON public.login_streaks TO service_role;
ALTER TABLE public.login_streaks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "login_streaks_own" ON public.login_streaks;
CREATE POLICY "login_streaks_own" ON public.login_streaks
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.badges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  badge_type text NOT NULL DEFAULT 'login_streak',
  badge_level text NOT NULL UNIQUE,
  requirement_value int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.badges TO authenticated;
GRANT ALL ON public.badges TO service_role;
ALTER TABLE public.badges ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "badges_read_all_auth" ON public.badges;
CREATE POLICY "badges_read_all_auth" ON public.badges
  FOR SELECT TO authenticated USING (true);

CREATE TABLE IF NOT EXISTS public.user_badges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  badge_id uuid NOT NULL REFERENCES public.badges(id) ON DELETE CASCADE,
  achieved_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, badge_id)
);

CREATE INDEX IF NOT EXISTS idx_user_badges_user_id ON public.user_badges (user_id);

GRANT SELECT, INSERT, DELETE ON public.user_badges TO authenticated;
GRANT ALL ON public.user_badges TO service_role;
ALTER TABLE public.user_badges ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "user_badges_own" ON public.user_badges;
CREATE POLICY "user_badges_own" ON public.user_badges
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

INSERT INTO public.badges (badge_type, badge_level, requirement_value) VALUES
  ('login_streak', 'Rookie', 1),
  ('login_streak', 'Apprentice', 7),
  ('login_streak', 'Warrior', 15),
  ('login_streak', 'Elite', 30),
  ('login_streak', 'Legend', 60)
ON CONFLICT (badge_level) DO NOTHING;
