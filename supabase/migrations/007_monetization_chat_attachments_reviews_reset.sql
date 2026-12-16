-- Migration 007: Organization Subscriptions & PayMongo Checkout, Community Sponsor Ads,
-- Voluntary Tips, Chat Attachments & Offer Decline Reasons, Conversation Notifications,
-- Forgot Password OTP Reset Codes, and Center Reviews & Complaints.

-- 1. User subscription fields
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS subscription_plan TEXT NOT NULL DEFAULT 'free',
  ADD COLUMN IF NOT EXISTS subscription_cycle TEXT,
  ADD COLUMN IF NOT EXISTS subscription_expires_at TIMESTAMPTZ;

-- 2. Payment transactions (subscriptions & voluntary tips via PayMongo / GCash)
CREATE TABLE IF NOT EXISTS public.payment_transactions (
  id BIGSERIAL PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  kind TEXT NOT NULL DEFAULT 'subscription',
  plan_code TEXT,
  billing_cycle TEXT,
  amount_php INTEGER NOT NULL,
  payment_method TEXT NOT NULL DEFAULT 'gcash',
  provider TEXT NOT NULL DEFAULT 'paymongo',
  provider_session_id TEXT,
  checkout_url TEXT,
  status TEXT NOT NULL DEFAULT 'pending',
  reference_code TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  paid_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_user_id
  ON public.payment_transactions(user_id, created_at DESC);

-- 3. Community Sponsor Ads (hidden for Partner Plus / Organization Pro subscribers)
CREATE TABLE IF NOT EXISTS public.sponsor_ads (
  id BIGSERIAL PRIMARY KEY,
  sponsor_name TEXT NOT NULL,
  headline TEXT NOT NULL,
  description TEXT NOT NULL,
  cta_label TEXT NOT NULL DEFAULT 'Learn more',
  target_url TEXT NOT NULL,
  badge_text TEXT NOT NULL DEFAULT 'Sponsored · Community Partner',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.sponsor_ads (sponsor_name, headline, description, cta_label, target_url, badge_text)
SELECT * FROM (VALUES
  (
    'Davao Express Courier',
    'Deliver heavy donation boxes across Davao',
    'Book affordable same-day tricycle, motorcycle, or MPV drop-off via Lalamove or Maxim.',
    'Book delivery',
    'https://www.lalamove.com/en-ph/',
    'Sponsored · Delivery Partner'
  ),
  (
    'Mindanao Care Pharmacy',
    '20% off first-aid kits for community drives',
    'Stock up on bandages, alcohol, and basic medicines for Davao donation hubs.',
    'Explore partner',
    'https://www.google.com/maps/search/pharmacy+Davao+City',
    'Sponsored · Community Partner'
  ),
  (
    'Bayanihan Davao Printing',
    'Free tarp layout for verified charity drives',
    'Supporting local barangay relief and school supply drives across Davao City.',
    'View offer',
    'https://www.google.com/maps/search/printing+shop+Davao+City',
    'Sponsored · Local Partner'
  )
) AS v(sponsor_name, headline, description, cta_label, target_url, badge_text)
WHERE NOT EXISTS (SELECT 1 FROM public.sponsor_ads LIMIT 1);

-- 4. Chat message decline reasons & file/image attachments
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS decline_reason TEXT,
  ADD COLUMN IF NOT EXISTS attachment_url TEXT,
  ADD COLUMN IF NOT EXISTS attachment_name TEXT,
  ADD COLUMN IF NOT EXISTS attachment_type TEXT;

-- 5. Link notifications to conversations for single-card stacking & direct inline reply
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS conversation_id BIGINT REFERENCES public.conversations(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS idx_notifications_conversation_id
  ON public.notifications(conversation_id);

-- 6. Forgot password 6-digit verification codes
CREATE TABLE IF NOT EXISTS public.password_reset_codes (
  id BIGSERIAL PRIMARY KEY,
  email TEXT NOT NULL,
  code TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_password_reset_codes_email
  ON public.password_reset_codes(lower(email), created_at DESC);

-- 7. Center Reviews, Feedback & Complaints
CREATE TABLE IF NOT EXISTS public.center_reviews (
  id BIGSERIAL PRIMARY KEY,
  center_id BIGINT NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  user_id BIGINT NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  kind TEXT NOT NULL DEFAULT 'review',
  rating INTEGER,
  comment TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open',
  admin_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_center_reviews_center_id
  ON public.center_reviews(center_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_center_reviews_kind_status
  ON public.center_reviews(kind, status, created_at DESC);

-- 8. Storage bucket for chat file & image attachments (up to 5 MB)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'chat-attachments',
  'chat-attachments',
  TRUE,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO UPDATE
SET public = TRUE,
    file_size_limit = 5242880,
    allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf'];

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'chat_attachments_public_read'
  ) THEN
    CREATE POLICY "chat_attachments_public_read" ON storage.objects
      FOR SELECT TO public USING (bucket_id = 'chat-attachments');
  END IF;
END $$;

-- 9. Enable RLS on new tables & grant full privileges to service_role (Edge Function API)
ALTER TABLE public.payment_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sponsor_ads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.password_reset_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.center_reviews ENABLE ROW LEVEL SECURITY;

GRANT ALL ON TABLE public.payment_transactions TO service_role;
GRANT ALL ON TABLE public.sponsor_ads TO service_role;
GRANT ALL ON TABLE public.password_reset_codes TO service_role;
GRANT ALL ON TABLE public.center_reviews TO service_role;

GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.payment_transactions_id_seq TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.sponsor_ads_id_seq TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.password_reset_codes_id_seq TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.center_reviews_id_seq TO service_role;

NOTIFY pgrst, 'reload schema';
