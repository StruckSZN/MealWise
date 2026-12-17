-- Household invitation links. Raw tokens are returned once by a SECURITY DEFINER RPC;
-- only SHA-256 token hashes are stored. Links expire after seven days.
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.household_invitations (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 invite_email text not null check (char_length(invite_email) between 3 and 254),
 role text not null default 'member' check (role = 'member'),
 token_hash text not null unique,
 invited_by uuid not null references public.profiles(id) on delete restrict,
 status text not null default 'pending' check (status in ('pending','accepted','revoked')),
 expires_at timestamptz not null default (now() + interval '7 days'),
 accepted_at timestamptz,
 accepted_by uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now(),
 check ((status = 'accepted') = (accepted_at is not null))
);

create index if not exists household_invitations_household_status_idx
 on public.household_invitations(household_id,status,created_at desc);
create unique index if not exists household_invitations_one_pending_email_idx
 on public.household_invitations(household_id,invite_email) where status='pending';

alter table public.household_invitations enable row level security;
revoke all on table public.household_invitations from public,anon,authenticated;
grant select on table public.household_invitations to authenticated;
drop policy if exists household_invitations_admin_select on public.household_invitations;
create policy household_invitations_admin_select
 on public.household_invitations for select to authenticated
 using (public.has_household_role(household_id,array['owner','admin']));

create or replace function public.create_household_invitation(
 p_household_id uuid,
 p_invitee_email text
)
returns text
language plpgsql
security definer
set search_path=public,extensions,pg_temp
as $$
declare
 v_actor uuid:=auth.uid();
 v_email text:=lower(trim(coalesce(p_invitee_email,'')));
 v_actor_email text;
 v_token text;
begin
 if v_actor is null or not public.has_household_role(p_household_id,array['owner','admin']) then
  raise exception 'Only household owners and admins can invite members.';
 end if;
 if char_length(v_email)<3 or char_length(v_email)>254 or position('@' in v_email)<=1 or v_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+
  raise exception 'Enter a valid email address.';
 end if;

 select lower(email) into v_actor_email from auth.users where id=v_actor;
 if v_actor_email=v_email then
  raise exception 'You are already a member of this household.';
 end if;
 if exists(
  select 1 from public.household_members hm
  join auth.users u on u.id=hm.user_id
  where hm.household_id=p_household_id and lower(u.email)=v_email
 ) then
  raise exception 'That person is already a member of this household.';
 end if;

 -- Re-issuing an invitation invalidates the previous pending link.
 update public.household_invitations
 set status='revoked'
 where household_id=p_household_id and invite_email=v_email and status='pending';

 v_token:=encode(gen_random_bytes(32),'hex');
 insert into public.household_invitations(household_id,invite_email,role,token_hash,invited_by)
 values(p_household_id,v_email,'member',encode(digest(v_token,'sha256'),'hex'),v_actor);
 return v_token;
end;
$$;

create or replace function public.accept_household_invitation(p_token text)
returns uuid
language plpgsql
security definer
set search_path=public,extensions,pg_temp
as $$
declare
 v_actor uuid:=auth.uid();
 v_email text;
 v_invitation public.household_invitations%rowtype;
begin
 if v_actor is null then
  raise exception 'Sign in before accepting a household invitation.';
 end if;
 if p_token is null or p_token !~ '^[a-f0-9]{64}$' then
  raise exception 'This invitation link is invalid or has expired.';
 end if;

 select lower(email) into v_email from auth.users where id=v_actor and email_confirmed_at is not null;
 if v_email is null then
  raise exception 'Confirm the email address on your account before accepting an invitation.';
 end if;

 select * into v_invitation
 from public.household_invitations
 where token_hash=encode(digest(p_token,'sha256'),'hex')
 for update;

 if not found or v_invitation.status<>'pending' or v_invitation.expires_at<=now() then
  raise exception 'This invitation link is invalid or has expired.';
 end if;
 if v_invitation.invite_email<>v_email then
  raise exception 'Sign in with the email address this invitation was sent to.';
 end if;
 if exists(
  select 1 from public.household_members
  where user_id=v_actor and household_id<>v_invitation.household_id
 ) then
  raise exception 'This account already belongs to another household. Household switching is not available yet.';
 end if;

 insert into public.household_members(household_id,user_id,role)
 values(v_invitation.household_id,v_actor,'member')
 on conflict(household_id,user_id) do nothing;

 update public.household_invitations
 set status='accepted',accepted_at=now(),accepted_by=v_actor
 where id=v_invitation.id;

 return v_invitation.household_id;
end;
$$;

create or replace function public.revoke_household_invitation(
 p_household_id uuid,
 p_invitation_id uuid
)
returns void
language plpgsql
security definer
set search_path=public,extensions,pg_temp
as $$
begin
 if auth.uid() is null or not public.has_household_role(p_household_id,array['owner','admin']) then
  raise exception 'Only household owners and admins can revoke invitations.';
 end if;
 update public.household_invitations
 set status='revoked'
 where id=p_invitation_id and household_id=p_household_id and status='pending';
 if not found then
  raise exception 'Pending invitation not found.';
 end if;
end;
$$;

revoke all on function public.create_household_invitation(uuid,text) from public,anon;
revoke all on function public.accept_household_invitation(text) from public,anon;
revoke all on function public.revoke_household_invitation(uuid,uuid) from public,anon;
grant execute on function public.create_household_invitation(uuid,text) to authenticated;
grant execute on function public.accept_household_invitation(text) to authenticated;
grant execute on function public.revoke_household_invitation(uuid,uuid) to authenticated;
 then
  raise exception 'Enter a valid email address.';
 end if;

 select lower(email) into v_actor_email from auth.users where id=v_actor;
 if v_actor_email=v_email then
  raise exception 'You are already a member of this household.';
 end if;
 if exists(
  select 1 from public.household_members hm
  join auth.users u on u.id=hm.user_id
  where hm.household_id=p_household_id and lower(u.email)=v_email
 ) then
  raise exception 'That person is already a member of this household.';
 end if;

 -- Re-issuing an invitation invalidates the previous pending link.
 update public.household_invitations
 set status='revoked'
 where household_id=p_household_id and invite_email=v_email and status='pending';

 v_token:=encode(gen_random_bytes(32),'hex');
 insert into public.household_invitations(household_id,invite_email,role,token_hash,invited_by)
 values(p_household_id,v_email,'member',encode(digest(v_token,'sha256'),'hex'),v_actor);
 return v_token;
end;
$$;

create or replace function public.accept_household_invitation(p_token text)
returns uuid
language plpgsql
security definer
set search_path=public,extensions,pg_temp
as $$
declare
 v_actor uuid:=auth.uid();
 v_email text;
 v_invitation public.household_invitations%rowtype;
begin
 if v_actor is null then
  raise exception 'Sign in before accepting a household invitation.';
 end if;
 if p_token is null or p_token !~ '^[a-f0-9]{64}$' then
  raise exception 'This invitation link is invalid or has expired.';
 end if;

 select lower(email) into v_email from auth.users where id=v_actor;
 if v_email is null then
  raise exception 'Your account email could not be verified.';
 end if;

 select * into v_invitation
 from public.household_invitations
 where token_hash=encode(digest(p_token,'sha256'),'hex')
 for update;

 if not found or v_invitation.status<>'pending' or v_invitation.expires_at<=now() then
  raise exception 'This invitation link is invalid or has expired.';
 end if;
 if v_invitation.invite_email<>v_email then
  raise exception 'Sign in with the email address this invitation was sent to.';
 end if;
 if exists(
  select 1 from public.household_members
  where user_id=v_actor and household_id<>v_invitation.household_id
 ) then
  raise exception 'This account already belongs to another household. Household switching is not available yet.';
 end if;

 insert into public.household_members(household_id,user_id,role)
 values(v_invitation.household_id,v_actor,'member')
 on conflict(household_id,user_id) do nothing;

 update public.household_invitations
 set status='accepted',accepted_at=now(),accepted_by=v_actor
 where id=v_invitation.id;

 return v_invitation.household_id;
end;
$$;

create or replace function public.revoke_household_invitation(
 p_household_id uuid,
 p_invitation_id uuid
)
returns void
language plpgsql
security definer
set search_path=public,extensions,pg_temp
as $$
begin
 if auth.uid() is null or not public.has_household_role(p_household_id,array['owner','admin']) then
  raise exception 'Only household owners and admins can revoke invitations.';
 end if;
 update public.household_invitations
 set status='revoked'
 where id=p_invitation_id and household_id=p_household_id and status='pending';
 if not found then
  raise exception 'Pending invitation not found.';
 end if;
end;
$$;

revoke all on function public.create_household_invitation(uuid,text) from public,anon;
revoke all on function public.accept_household_invitation(text) from public,anon;
revoke all on function public.revoke_household_invitation(uuid,uuid) from public,anon;
grant execute on function public.create_household_invitation(uuid,text) to authenticated;
grant execute on function public.accept_household_invitation(text) to authenticated;
grant execute on function public.revoke_household_invitation(uuid,uuid) to authenticated;
