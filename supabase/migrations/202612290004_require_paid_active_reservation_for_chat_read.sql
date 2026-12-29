-- Require a fully paid, non-cancelled reservation before changing chat read state.
-- Keep this RPC aligned with reservation_send_message's paid-booking gate.
CREATE OR REPLACE FUNCTION public.reservation_mark_messages_read(p_conversation_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer;
  v_payment_status text;
  v_reservation_status public.reservation_status;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT r.payment_status, r.status
    INTO v_payment_status, v_reservation_status
  FROM public.reservation_conversations c
  JOIN public.reservations r ON r.id = c.reservation_id
  WHERE c.id = p_conversation_id
    AND (c.guest_id = v_uid OR c.owner_id = v_uid);

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Conversation not found or access denied';
  END IF;

  IF v_payment_status <> 'paid'
     OR v_reservation_status IN ('cancelled', 'declined') THEN
    RAISE EXCEPTION 'Chat is unavailable for this reservation';
  END IF;

  UPDATE public.reservation_messages
  SET read_at = now()
  WHERE conversation_id = p_conversation_id
    AND sender_id <> v_uid
    AND read_at IS NULL;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$function$;
