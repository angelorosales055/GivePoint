-- Migration 008: Center Cover Photos, Drop-Off QR Handover Codes,
-- Emergency Relief Alerts, and Storage Bucket for Center Photos.

-- 1. Center cover photo URL
ALTER TABLE public.centers
  ADD COLUMN IF NOT EXISTS cover_photo_url TEXT;

-- 2. Donation offer drop-off handover verification code
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS handover_code TEXT,
  ADD COLUMN IF NOT EXISTS handover_verified_at TIMESTAMPTZ;

-- 3. Emergency / Calamity Relief Drive Alerts (Davao City)
CREATE TABLE IF NOT EXISTS public.emergency_alerts (
  id BIGSERIAL PRIMARY KEY,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  barangay TEXT NOT NULL DEFAULT 'Davao City',
  center_id BIGINT REFERENCES public.centers(id) ON DELETE SET NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by BIGINT REFERENCES public.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_emergency_alerts_active
  ON public.emergency_alerts(is_active, created_at DESC);

-- 4. Public storage bucket for donation center photos (up to 5 MB)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'center-photos',
  'center-photos',
  TRUE,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET public = TRUE,
    file_size_limit = 5242880,
    allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'center_photos_public_read'
  ) THEN
    CREATE POLICY "center_photos_public_read" ON storage.objects
      FOR SELECT TO public USING (bucket_id = 'center-photos');
  END IF;
END $$;

-- 5. Enable RLS & grant service_role privileges
ALTER TABLE public.emergency_alerts ENABLE ROW LEVEL SECURITY;

GRANT ALL ON TABLE public.emergency_alerts TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.emergency_alerts_id_seq TO service_role;

NOTIFY pgrst, 'reload schema';
