-- =============================================================================
-- 02_vqr_tables_and_seed.sql
-- VQR (Verbal, Quantitative, Reasoning) tests, questions, results, & seed data.
-- =============================================================================

-- ============ VQR TESTS ============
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

-- ============ VQR QUESTIONS ============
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

-- ============ VQR RESULTS ============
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

-- ============ SEED VQR TESTS & QUESTIONS ============
DO $$
DECLARE t_id uuid;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.vqr_tests LIMIT 1) THEN
    -- QUANT: Time & Work
    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Time & Work Basics', 'quantitative', 'Time & Work', 'medium')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, 'A can do a work in 10 days, B in 15 days. Together they finish in?', '6 days', '5 days', '7 days', '8 days', 'a', 'Time & Work', 'easy'),
      (t_id, 'If 8 men complete a job in 12 days, how many days for 16 men?', '6', '4', '8', '10', 'a', 'Time & Work', 'easy'),
      (t_id, 'A works twice as fast as B. Together 12 days. B alone?', '18', '24', '36', '30', 'c', 'Time & Work', 'medium'),
      (t_id, 'A finishes 1/3 of work in 5 days. Total days?', '15', '10', '12', '20', 'a', 'Time & Work', 'easy'),
      (t_id, 'Pipe A fills in 6h, B empties in 12h. Together fills in?', '12h', '8h', '10h', '6h', 'a', 'Time & Work', 'medium');

    -- QUANT: Percentages
    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Percentages Sprint', 'quantitative', 'Percentages', 'easy')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, '25% of 240 is?', '60', '50', '70', '48', 'a', 'Percentages', 'easy'),
      (t_id, 'A number increased by 20% becomes 180. Number?', '150', '160', '140', '120', 'a', 'Percentages', 'easy'),
      (t_id, 'What % is 45 of 180?', '25%', '20%', '30%', '15%', 'a', 'Percentages', 'easy'),
      (t_id, 'Price rises 10% then falls 10%. Net change?', '-1%', '0%', '+1%', '-10%', 'a', 'Percentages', 'medium'),
      (t_id, 'If 30% of x = 45, x = ?', '150', '135', '120', '90', 'a', 'Percentages', 'easy');

    -- REASONING: Blood Relations
    INSERT INTO public.vqr_tests (title, category, topic, difficulty)
    VALUES ('Blood Relations', 'reasoning', 'Blood Relations', 'medium')
    RETURNING id INTO t_id;

    INSERT INTO public.vqr_questions (test_id, question, option_a, option_b, option_c, option_d, correct_answer, topic, difficulty) VALUES
      (t_id, 'A is B''s brother. C is A''s mother. D is C''s father. How is D to B?', 'Grandfather', 'Father', 'Uncle', 'Brother', 'a', 'Blood Relations', 'medium'),
      (t_id, 'Pointing to a man: "His son is my son''s uncle." Who is the man?', 'Father', 'Brother', 'Uncle', 'Grandfather', 'a', 'Blood Relations', 'medium'),
      (t_id, 'X is Y''s father. Y is Z''s mother. Z is X''s?', 'Grandchild', 'Son', 'Nephew', 'Cousin', 'a', 'Blood Relations', 'easy'),
      (t_id, 'Rita''s father''s only daughter is Rita. Rita has how many sisters?', '0', '1', '2', 'Unknown', 'a', 'Blood Relations', 'easy'),
      (t_id, 'A''s mother is sister of B''s father. Relation A to B?', 'Cousin', 'Nephew', 'Brother', 'Uncle', 'a', 'Blood Relations', 'medium');

    -- VERBAL: Synonyms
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
