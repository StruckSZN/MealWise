-- Minimal Supabase Auth compatibility layer for local PostgreSQL migration/RLS tests.
-- This is a test harness only; production uses Supabase's managed auth schema.
create role anon nologin;
create role authenticated nologin;

create schema auth;
create table auth.users (
 id uuid primary key,
 email text,
 email_confirmed_at timestamptz,
 raw_user_meta_data jsonb not null default '{}'::jsonb
);

create or replace function auth.uid()
returns uuid
language sql
stable
as $$
 select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;

grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;
grant usage on schema public to anon, authenticated;
