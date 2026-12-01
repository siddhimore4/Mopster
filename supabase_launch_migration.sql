-- ============================================================================
-- Mopster Launch-Readiness Non-Destructive SQL Migration
-- Run this in your Supabase SQL Editor before public launch.
-- IMPORTANT: Review Section 5 (RLS Policies) before enabling strict policies
-- so your Business Owner Portal uses an authenticated Supabase Auth admin user.
-- ============================================================================

-- 1. Remove any legacy hardcoded/seed ratings on public.services
--    Genuine ratings will only appear once customers submit reviews for completed bookings.
UPDATE public.services
SET rating = NULL,
    review_count = 0
WHERE rating IS NOT NULL OR COALESCE(review_count, 0) > 0;

-- Remove old single Car Wash row if you want strictly External & Deep Cleaning in `services`
-- (Optional: non-destructive; left commented if historical bookings reference it)
-- DELETE FROM public.services WHERE id = 'car_wash_doorstep';

-- Insert configurable Car Washing subcategories & Solar Cleaning (with base_price = 0 until configured by owner)
INSERT INTO public.services (id, title, category, short_description, full_description, base_price, duration, rating, review_count, inclusions, exclusions, tag, is_popular)
VALUES
  ('car_wash_external', 'External', 'carWashing', '', '', 0, 'To be confirmed', NULL, 0, ARRAY[]::text[], ARRAY[]::text[], '', false),
  ('car_wash_deep', 'Deep Cleaning', 'carWashing', '', '', 0, 'To be confirmed', NULL, 0, ARRAY[]::text[], ARRAY[]::text[], '', false),
  ('solar_cleaning', 'Solar Cleaning', 'solarCleaning', '', '', 0, 'To be confirmed', NULL, 0, ARRAY[]::text[], ARRAY[]::text[], '', false)
ON CONFLICT (id) DO NOTHING;


-- 2. Non-destructive additive columns on public.bookings for advance payment, cancellation review, and worker assignment
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS customer_id uuid REFERENCES auth.users(id),
  ADD COLUMN IF NOT EXISTS advance_amount numeric DEFAULT 100,
  ADD COLUMN IF NOT EXISTS advance_status text DEFAULT 'Unpaid (₹100 Due)',
  ADD COLUMN IF NOT EXISTS advance_reference text DEFAULT '',
  ADD COLUMN IF NOT EXISTS cancellation_reason text DEFAULT '',
  ADD COLUMN IF NOT EXISTS refund_status text DEFAULT '',
  ADD COLUMN IF NOT EXISTS refund_review_note text DEFAULT '',
  ADD COLUMN IF NOT EXISTS worker_name text DEFAULT '',
  ADD COLUMN IF NOT EXISTS worker_phone text DEFAULT '',
  ADD COLUMN IF NOT EXISTS worker_background_verified boolean DEFAULT false;

CREATE INDEX IF NOT EXISTS idx_bookings_created_at ON public.bookings (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_bookings_customer_id ON public.bookings (customer_id);
CREATE INDEX IF NOT EXISTS idx_bookings_status ON public.bookings (booking_status);


-- 3. Customer & Admin Profiles table (missing in initial DB)
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  phone text,
  full_name text DEFAULT '',
  email text,
  dhule_area text DEFAULT 'Deopur',
  home_address text DEFAULT '',
  additional_addresses text[] DEFAULT ARRAY[]::text[],
  role text NOT NULL DEFAULT 'customer' CHECK (role IN ('customer', 'admin', 'dispatcher')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users read own profile" ON public.profiles;
CREATE POLICY "Users read own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

DROP POLICY IF EXISTS "Users upsert own profile" ON public.profiles;
CREATE POLICY "Users upsert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id AND role = 'customer');

DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id AND role = (SELECT p.role FROM public.profiles p WHERE p.id = auth.uid()));


-- 4. Verified Customer Reviews table (enforces completed booking & no duplicates)
CREATE TABLE IF NOT EXISTS public.service_reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id text NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE CASCADE,
  service_id text NOT NULL,
  service_title text DEFAULT '',
  customer_id uuid REFERENCES auth.users(id),
  customer_name text DEFAULT 'Verified Customer',
  rating numeric NOT NULL CHECK (rating >= 1 AND rating <= 5),
  comment text DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION public.validate_and_sync_service_review()
RETURNS trigger AS $$
DECLARE
  b_status text;
  b_service text;
  b_cust uuid;
BEGIN
  SELECT booking_status, service_id, customer_id
    INTO b_status, b_service, b_cust
    FROM public.bookings
    WHERE id = NEW.booking_id;

  IF b_status IS NULL OR lower(b_status) <> 'completed' THEN
    RAISE EXCEPTION 'Only completed bookings can be reviewed.';
  END IF;

  IF b_cust IS NOT NULL AND auth.uid() IS NOT NULL AND b_cust <> auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized: only the booking owner can submit a review.';
  END IF;

  IF NEW.service_id IS NULL OR NEW.service_id = '' THEN
    NEW.service_id := b_service;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_validate_service_review ON public.service_reviews;
CREATE TRIGGER trg_validate_service_review
  BEFORE INSERT ON public.service_reviews
  FOR EACH ROW EXECUTE FUNCTION public.validate_and_sync_service_review();

CREATE OR REPLACE FUNCTION public.recalculate_service_rating()
RETURNS trigger AS $$
BEGIN
  UPDATE public.services s
  SET rating = sub.avg_rating,
      review_count = sub.total_cnt
  FROM (
    SELECT service_id, ROUND(AVG(rating)::numeric, 1) AS avg_rating, COUNT(*)::int AS total_cnt
    FROM public.service_reviews
    WHERE service_id = COALESCE(NEW.service_id, OLD.service_id)
    GROUP BY service_id
  ) sub
  WHERE s.id = sub.service_id;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_recalculate_service_rating ON public.service_reviews;
CREATE TRIGGER trg_recalculate_service_rating
  AFTER INSERT OR UPDATE OR DELETE ON public.service_reviews
  FOR EACH ROW EXECUTE FUNCTION public.recalculate_service_rating();

ALTER TABLE public.service_reviews ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read genuine service reviews" ON public.service_reviews;
CREATE POLICY "Anyone can read genuine service reviews"
  ON public.service_reviews FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Customers insert review for own completed booking" ON public.service_reviews;
CREATE POLICY "Customers insert review for own completed booking"
  ON public.service_reviews FOR INSERT
  WITH CHECK (auth.uid() IS NOT NULL);


-- 5. Strict Launch RLS Policies on public.bookings
--    NOTE: Before running this block, create an admin user in Supabase Auth,
--    set their `public.profiles.role = 'admin'`, and update AdminLoginScreen /
--    owner-dashboard/index.html to sign in with Supabase Auth (`signInWithPassword`).
--    Until then, unauthenticated anon dashboard queries will receive 0 rows once enabled.

-- ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
--
-- DROP POLICY IF EXISTS "Customer or admin reads bookings" ON public.bookings;
-- CREATE POLICY "Customer or admin reads bookings"
--   ON public.bookings FOR SELECT
--   USING (
--     auth.uid() = customer_id
--     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
--   );
--
-- DROP POLICY IF EXISTS "Authenticated customer inserts own booking" ON public.bookings;
-- CREATE POLICY "Authenticated customer inserts own booking"
--   ON public.bookings FOR INSERT
--   WITH CHECK (
--     auth.uid() IS NOT NULL
--     AND (customer_id IS NULL OR customer_id = auth.uid())
--     AND booking_status = 'Pending Approval'
--   );
--
-- DROP POLICY IF EXISTS "Admin or owner updates booking" ON public.bookings;
-- CREATE POLICY "Admin or owner updates booking"
--   ON public.bookings FOR UPDATE
--   USING (
--     auth.uid() = customer_id
--     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
--   );
