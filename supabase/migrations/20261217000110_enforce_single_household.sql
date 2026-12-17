-- Enforce the documented one-household-per-user invariant at the database boundary.
-- The same transaction-scoped advisory lock is used by household creation and invite
-- acceptance so concurrent requests cannot attach one account to two households.
create or replace function public.create_household(household_name text)
returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_new_id uuid;
 v_actor uuid:=auth.uid();
 v_cleaned text:=trim(coalesce(household_name,''));
begin
 if v_actor is null then
  raise exception 'Authentication is required to create a household.';
 end if;
 if char_length(v_cleaned)<1 or char_length(v_cleaned)>80 then
  raise exception 'Household names must be between 1 and 80 characters.';
 end if;

 perform pg_advisory_xact_lock(hashtextextended(v_actor::text,0));
 if exists(select 1 from public.household_members where user_id=v_actor) then
  raise exception 'This account already belongs to a household. Household switching is not available yet.';
 end if;

 insert into public.households(name,created_by)
 values(v_cleaned,v_actor) returning id into v_new_id;
 insert into public.household_members(household_id,user_id,role)
 values(v_new_id,v_actor,'owner');
 return v_new_id;
end;
$$;
revoke all on function public.create_household(text) from public,anon;
grant execute on function public.create_household(text) to authenticated;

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

 select lower(email) into v_email
 from auth.users
 where id=v_actor and email_confirmed_at is not null;
 if v_email is null then
  raise exception 'Confirm the email address on your account before accepting an invitation.';
 end if;

 -- Serialize household attachment for this account, including concurrent accepts.
 perform pg_advisory_xact_lock(hashtextextended(v_actor::text,0));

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
revoke all on function public.accept_household_invitation(text) from public,anon;
grant execute on function public.accept_household_invitation(text) to authenticated;
