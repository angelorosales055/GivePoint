-- Migration 005: In-app Donor <-> Organization chat + donation offers,
-- center urgent item needs & notes, and email OTP verification codes.

-- 1. Urgent item needs & center donation notes
ALTER TABLE public.centers
  ADD COLUMN IF NOT EXISTS needs_note text;

ALTER TABLE public.center_item_categories
  ADD COLUMN IF NOT EXISTS is_urgent boolean NOT NULL DEFAULT false;

-- Seed helpful Davao City needs notes & urgent categories on existing hubs
UPDATE public.centers
SET needs_note = 'Urgently collecting canned goods, clean blankets, and basic OTC medical kits for Barangay Talomo families.'
WHERE name = 'Barangay Talomo Community Drop-off' AND needs_note IS NULL;

UPDATE public.centers
SET needs_note = 'Looking for notebooks, pencils, storybooks, and school bags for elementary students in Ma-a.'
WHERE name = 'Ma-a Central Elementary School Donation Hub' AND needs_note IS NULL;

UPDATE public.centers
SET needs_note = 'Priority need: unopened gauze, 70% rubbing alcohol, surgical masks, and sealed hygiene supplies for patients.'
WHERE name = 'SPMC Patient Assistance & Medical Aid Desk' AND needs_note IS NULL;

UPDATE public.centers
SET needs_note = 'Urgently needing dry dog/cat kibble, wet food pouches, clean towels, and pet antiseptics for rescued strays.'
WHERE name = 'Bantay Hayop Davao Animal Shelter' AND needs_note IS NULL;

UPDATE public.centers
SET needs_note = 'Accepting ready-to-eat food packs, bottled water, lightly used clothes, and family hygiene kits.'
WHERE name = 'Barangay Poblacion Relief & Care Center' AND needs_note IS NULL;

UPDATE public.center_item_categories cic
SET is_urgent = true
FROM public.centers c, public.item_categories ic
WHERE cic.center_id = c.id
  AND cic.item_category_id = ic.id
  AND (
    (c.name = 'SPMC Patient Assistance & Medical Aid Desk' AND ic.name = 'Medical supplies')
    OR (c.name = 'Bantay Hayop Davao Animal Shelter' AND ic.name = 'Pet food & supplies')
    OR (c.name = 'Ma-a Central Elementary School Donation Hub' AND ic.name = 'School supplies')
    OR (c.name = 'Barangay Talomo Community Drop-off' AND ic.name IN ('Food', 'Medical supplies'))
    OR (c.name = 'Barangay Poblacion Relief & Care Center' AND ic.name = 'Food')
  );

-- 2. Donor <-> Organization Conversations & Messages (with Donation Offers)
CREATE TABLE IF NOT EXISTS public.conversations (
  id bigserial PRIMARY KEY,
  center_id bigint NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  donor_id bigint NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  organization_id bigint NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  last_message_text text,
  last_message_at timestamptz NOT NULL DEFAULT now(),
  donor_unread_count integer NOT NULL DEFAULT 0,
  org_unread_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (center_id, donor_id)
);

CREATE INDEX IF NOT EXISTS idx_conversations_donor
  ON public.conversations (donor_id, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_conversations_org
  ON public.conversations (organization_id, last_message_at DESC);

CREATE TABLE IF NOT EXISTS public.messages (
  id bigserial PRIMARY KEY,
  conversation_id bigint NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  sender_id bigint NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  message_type text NOT NULL DEFAULT 'text'
    CHECK (message_type IN ('text', 'donation_offer')),
  body text NOT NULL,
  offered_items jsonb NOT NULL DEFAULT '[]'::jsonb,
  dropoff_schedule text,
  offer_status text
    CHECK (offer_status IS NULL OR offer_status IN ('pending', 'confirmed', 'received', 'declined')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_messages_conversation
  ON public.messages (conversation_id, created_at ASC);

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- 3. Email OTP verification codes (hashed)
CREATE TABLE IF NOT EXISTS public.email_verification_codes (
  id bigserial PRIMARY KEY,
  email text NOT NULL,
  purpose text NOT NULL DEFAULT 'signup',
  code_hash text NOT NULL,
  attempts integer NOT NULL DEFAULT 0,
  expires_at timestamptz NOT NULL,
  consumed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_email_otp_lookup
  ON public.email_verification_codes (email, purpose, created_at DESC);

ALTER TABLE public.email_verification_codes ENABLE ROW LEVEL SECURITY;
