-- Owner-managed apartment listing fields exposed through a checked RPC.
create or replace function public.owner_update_apartment_listing(
  p_apartment_id uuid,
  p_title text,
  p_nightly_price bigint,
  p_max_guests integer
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_title is null or char_length(trim(p_title)) < 3 or char_length(trim(p_title)) > 120 then
    raise exception 'Apartment title must contain 3 to 120 characters';
  end if;
  if p_nightly_price is null or p_nightly_price <= 0 then
    raise exception 'Nightly price must be positive';
  end if;
  if p_max_guests is null or p_max_guests < 1 or p_max_guests > 30 then
    raise exception 'Guest capacity must be between 1 and 30';
  end if;

  update public.apartments
  set title = trim(p_title),
      nightly_price = p_nightly_price,
      max_guests = p_max_guests,
      updated_at = now()
  where id = p_apartment_id
    and owner_id = auth.uid();

  if not found then raise exception 'Apartment not found or access denied'; end if;
end;
$$;

revoke all on function public.owner_update_apartment_listing(uuid,text,bigint,integer) from public;
grant execute on function public.owner_update_apartment_listing(uuid,text,bigint,integer) to authenticated;
