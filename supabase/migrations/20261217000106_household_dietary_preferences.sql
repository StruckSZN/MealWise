create table if not exists public.household_dietary_preferences (
 household_id uuid primary key references public.households(id) on delete cascade,
 dietary_patterns text[] not null default '{}',
 allergens text[] not null default '{}',
 disliked_ingredients text[] not null default '{}',
 updated_by uuid not null references public.profiles(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
drop trigger if exists household_dietary_preferences_set_updated_at on public.household_dietary_preferences;
create trigger household_dietary_preferences_set_updated_at before update on public.household_dietary_preferences
 for each row execute procedure public.set_updated_at();
alter table public.household_dietary_preferences enable row level security;
drop policy if exists household_dietary_preferences_select_members on public.household_dietary_preferences;
create policy household_dietary_preferences_select_members on public.household_dietary_preferences
 for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
revoke all on table public.household_dietary_preferences from anon,authenticated,public;
grant select on public.household_dietary_preferences to authenticated;

create or replace function public.save_household_dietary_preferences(
 p_household_id uuid,
 p_dietary_patterns text[],
 p_allergens text[],
 p_disliked_ingredients text[]
)
returns void
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_patterns text[];v_allergens text[];v_dislikes text[];
begin
 if auth.uid() is null or not public.has_household_role(p_household_id,array['owner','admin']) then
  raise exception 'Only household owners and admins can update shared dietary preferences.';
 end if;
 if cardinality(coalesce(p_dietary_patterns,'{}'::text[]))>20
   or cardinality(coalesce(p_allergens,'{}'::text[]))>40
   or cardinality(coalesce(p_disliked_ingredients,'{}'::text[]))>60 then
  raise exception 'Too many dietary preferences or exclusions.';
 end if;
 if exists(select 1 from unnest(coalesce(p_dietary_patterns,'{}'::text[])) x where char_length(trim(x))>80)
   or exists(select 1 from unnest(coalesce(p_allergens,'{}'::text[])) x where char_length(trim(x))>80)
   or exists(select 1 from unnest(coalesce(p_disliked_ingredients,'{}'::text[])) x where char_length(trim(x))>80) then
  raise exception 'Each preference or exclusion must be 80 characters or fewer.';
 end if;
 select coalesce(array_agg(distinct lower(trim(x)) order by lower(trim(x))),'{}'::text[]) into v_patterns
 from unnest(coalesce(p_dietary_patterns,'{}'::text[])) x where trim(x)<>'';
 select coalesce(array_agg(distinct lower(trim(x)) order by lower(trim(x))),'{}'::text[]) into v_allergens
 from unnest(coalesce(p_allergens,'{}'::text[])) x where trim(x)<>'';
 select coalesce(array_agg(distinct lower(trim(x)) order by lower(trim(x))),'{}'::text[]) into v_dislikes
 from unnest(coalesce(p_disliked_ingredients,'{}'::text[])) x where trim(x)<>'';

 insert into public.household_dietary_preferences(household_id,dietary_patterns,allergens,disliked_ingredients,updated_by)
 values(p_household_id,v_patterns,v_allergens,v_dislikes,auth.uid())
 on conflict(household_id) do update
 set dietary_patterns=excluded.dietary_patterns,
     allergens=excluded.allergens,
     disliked_ingredients=excluded.disliked_ingredients,
     updated_by=excluded.updated_by,
     updated_at=now();
end;
$$;
revoke all on function public.save_household_dietary_preferences(uuid,text[],text[],text[]) from public;
grant execute on function public.save_household_dietary_preferences(uuid,text[],text[],text[]) to authenticated;
