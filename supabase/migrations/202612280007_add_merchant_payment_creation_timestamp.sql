ALTER TABLE public.booking_payment_attempts
  ADD COLUMN IF NOT EXISTS merchant_created_at bigint
  NOT NULL DEFAULT ((extract(epoch FROM now()) * 1000)::bigint);
