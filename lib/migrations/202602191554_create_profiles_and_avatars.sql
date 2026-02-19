-- ============================================================
-- Phase 6.1 — Profile Management Infrastructure
-- Run this entire file in the Supabase SQL Editor.
-- ============================================================


-- ── 1. profiles table ────────────────────────────────────────
create table if not exists public.profiles (
  id             uuid        not null references auth.users (id) on delete cascade,
  display_name   text        not null default '',
  avatar_url     text,
  avatar_version integer     not null default 0,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),

  constraint profiles_pkey primary key (id),
  constraint display_name_length check (char_length(display_name) <= 50)
);

comment on table  public.profiles               is 'Public profile data for each authenticated user.';
comment on column public.profiles.avatar_version is 'Incremented on every avatar upload — used as a cache-bust query param (?v=N) by the client.';


-- ── 2. updated_at trigger ────────────────────────────────────
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace trigger profiles_set_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();


-- ── 3. Auto-create profile on signup ─────────────────────────
-- Extracts display_name from signup metadata if provided,
-- otherwise falls back to the local part of the email address.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      split_part(new.email, '@', 1)
    )
  );
  return new;
end;
$$;

create or replace trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();


-- ── 4. Row Level Security — profiles ─────────────────────────
alter table public.profiles enable row level security;

-- Any signed-in user can read any profile (needed for post author names in Phase 7).
create policy "Authenticated users can read all profiles"
  on public.profiles
  for select
  using (auth.role() = 'authenticated');

-- Users can only update their own row.
create policy "Users can update their own profile"
  on public.profiles
  for update
  using (auth.uid() = id)
  with check (auth.uid() = id);


-- ── 5. avatars storage bucket ────────────────────────────────
-- Bucket created manually via Supabase Dashboard → Storage → New bucket.
-- Settings applied in the dashboard (not reproducible via SQL):
--   Name:             avatars
--   Public:           true
--   File size limit:  2 MB  (2097152 bytes)
--   Allowed MIME types: image/jpeg, image/png, image/webp
--
-- Path convention: avatars/{userId}/avatar.{ext}
-- Fixed filename means every upload overwrites the previous file
-- with no orphaned objects accumulating in the bucket.


-- ── 6. Row Level Security — storage ──────────────────────────
-- Prerequisite: the 'avatars' bucket must exist before these policies run.

-- Anyone (even unauthenticated) can view avatars — they are public.
create policy "Public avatar read access"
  on storage.objects
  for select
  using (bucket_id = 'avatars');

-- Users can only upload into their own folder.
create policy "Users can upload their own avatar"
  on storage.objects
  for insert
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Users can only overwrite their own avatar.
create policy "Users can update their own avatar"
  on storage.objects
  for update
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Users can only delete their own avatar.
create policy "Users can delete their own avatar"
  on storage.objects
  for delete
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );