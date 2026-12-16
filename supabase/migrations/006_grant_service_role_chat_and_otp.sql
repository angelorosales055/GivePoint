-- Migration 006: Ensure service_role has full table & sequence privileges
-- on chat and email OTP tables and reload PostgREST schema cache.

GRANT ALL ON TABLE public.conversations TO service_role;
GRANT ALL ON TABLE public.messages TO service_role;
GRANT ALL ON TABLE public.email_verification_codes TO service_role;

GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.conversations_id_seq TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.messages_id_seq TO service_role;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.email_verification_codes_id_seq TO service_role;

NOTIFY pgrst, 'reload schema';
