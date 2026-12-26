-- Customer approval, referral attribution and protected approval state.
alter table public.profiles
  add column if not exists approval_status text not null default 'pending';

alter table public.profiles
  drop constraint if exists profiles_approval_status_check;
alter table public.profiles
  add constraint profiles_approval_status_check
  check (approval_status in ('pending', 'approved', 'rejected'));

-- Preserve access for every account that existed before this migration.
update public.profiles set approval_status = 'approved';

-- Ensure already-created Auth accounts have a profile and are not locked out.
insert into public.profiles (user_id, full_name, phone, approval_status)
select u.id,
       coalesce(u.raw_user_meta_data->>'full_name', ''),
       u.phone,
       'approved'
from auth.users u
on conflict (user_id) do nothing;

create or replace function public.tarazkala_protect_customer_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.tarazkala_is_admin() then
    if tg_op = 'INSERT' then
      new.approval_status := 'pending';
      new.referred_by := null;
    elsif tg_op = 'UPDATE' then
      if new.approval_status is distinct from old.approval_status then
        raise exception 'Only an administrator can change customer approval status.';
      end if;
      if new.referred_by is distinct from old.referred_by
         and current_setting('app.tarazkala_referral_attach', true) is distinct from 'on' then
        raise exception 'Referral attribution can only be set through the referral function.';
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_protect_customer_profile on public.profiles;
create trigger profiles_protect_customer_profile
before insert or update on public.profiles
for each row execute function public.tarazkala_protect_customer_profile();

create or replace function public.tarazkala_referral_owner(p_code text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select p.user_id
  from public.profiles p
  where upper(p.referral_code) = upper(trim(coalesce(p_code, '')))
  limit 1;
$$;
revoke all on function public.tarazkala_referral_owner(text) from public;
grant execute on function public.tarazkala_referral_owner(text) to anon, authenticated;

create or replace function public.tarazkala_attach_referral(p_code text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'Authentication required.';
  end if;

  select p.user_id into v_owner
  from public.profiles p
  where upper(p.referral_code) = upper(trim(coalesce(p_code, '')))
  limit 1;

  if v_owner is null then
    raise exception 'Referral code is invalid.';
  end if;
  if v_owner = v_user then
    raise exception 'Self referral is not allowed.';
  end if;

  perform set_config('app.tarazkala_referral_attach', 'on', true);

  update public.profiles
     set referred_by = v_owner,
         updated_at = now()
   where user_id = v_user
     and referred_by is null;

  if not found then
    raise exception 'Referral has already been assigned or profile is missing.';
  end if;
end;
$$;
revoke all on function public.tarazkala_attach_referral(text) from public;
grant execute on function public.tarazkala_attach_referral(text) to authenticated;

create index if not exists profiles_approval_status_idx
  on public.profiles(approval_status, created_at desc);
create index if not exists profiles_referred_by_idx
  on public.profiles(referred_by);
