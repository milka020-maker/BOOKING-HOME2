-- Tighten callable surface for trigger-only and authenticated-only SECURITY DEFINER functions.
REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;

-- Review eligibility is only meaningful for a signed-in guest.
REVOKE ALL ON FUNCTION public.guest_can_review_apartment(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.guest_can_review_apartment(uuid) TO authenticated;

-- Keep the GiST operator classes outside the exposed public API schema.
ALTER EXTENSION btree_gist SET SCHEMA extensions;
