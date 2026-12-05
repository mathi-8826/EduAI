-- =============================================================================
-- 04_streaks_and_badges.sql
-- Daily login streaks, achievement badge definitions, and user badge awards.
-- =============================================================================

-- ============ LOGIN STREAKS ============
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

-- ============ BADGES ============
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

-- ============ USER BADGES ============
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

-- ============ SEED BADGE LEVELS ============
INSERT INTO public.badges (badge_type, badge_level, requirement_value) VALUES
  ('login_streak', 'Rookie', 1),
  ('login_streak', 'Apprentice', 7),
  ('login_streak', 'Warrior', 15),
  ('login_streak', 'Elite', 30),
  ('login_streak', 'Legend', 60)
ON CONFLICT (badge_level) DO NOTHING;
