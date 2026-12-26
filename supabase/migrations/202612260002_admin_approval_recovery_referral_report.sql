-- Reliable admin approval RPC and server-side verification.
create or replace function public.tarazkala_set_customer_approval(
  p_user_id uuid,
  p_status text
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if not public.tarazkala_is_admin() then
    raise exception 'Only an administrator can change customer approval.';
  end if;

  if p_status not in ('approved', 'rejected', 'pending') then
    raise exception 'Invalid customer approval status.';
  end if;

  update public.profiles
     set approval_status = p_status,
         updated_at = now()
   where user_id = p_user_id
   returning approval_status into v_status;

  if v_status is null then
    raise exception 'Customer profile not found.';
  end if;

  return v_status;
end;
$$;

revoke all on function public.tarazkala_set_customer_approval(uuid, text) from public;
grant execute on function public.tarazkala_set_customer_approval(uuid, text) to authenticated;
