-- =============================================================================
-- 03_ai_interview_and_feedback.sql
-- AI Interview sessions, questions, answers, final feedback, & AI feedback.
-- =============================================================================

-- ============ AI INTERVIEWS ============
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

-- ============ AI INTERVIEW QUESTIONS ============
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

-- ============ AI INTERVIEW ANSWERS ============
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

-- ============ AI INTERVIEW FEEDBACK ============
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

-- ============ GENERAL AI FEEDBACK ============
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
