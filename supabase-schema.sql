-- FiberCheck shared workspace. Run once in Supabase SQL Editor.
create table if not exists public.team_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'inspector' check (role in ('admin','inspector')),
  created_at timestamptz not null default now()
);

create or replace function public.fibercheck_is_member()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.team_members where user_id = auth.uid()); $$;

create or replace function public.fibercheck_is_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.team_members where user_id = auth.uid() and role = 'admin'); $$;

revoke all on function public.fibercheck_is_member() from public;
revoke all on function public.fibercheck_is_admin() from public;
grant execute on function public.fibercheck_is_member() to authenticated;
grant execute on function public.fibercheck_is_admin() to authenticated;

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  name text not null,
  buildings integer not null default 1,
  floors integer not null default 1,
  house_start text not null default '',
  house_end text not null default '',
  max_loss numeric(8,2),
  status text not null default 'รอตรวจ' check (status in ('ผ่าน','ไม่ผ่าน','รอตรวจ')),
  fail_reason text not null default '',
  location text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.test_entries (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  record_id uuid not null,
  project_code text not null,
  building text not null default '',
  floor integer,
  core text not null,
  tx numeric(10,2),
  rx numeric(10,2),
  loss numeric(10,2),
  status text not null default 'รอตรวจ' check (status in ('ผ่าน','ไม่ผ่าน','รอตรวจ')),
  inspection_date date not null default current_date,
  photo_paths text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists test_entries_project_id_idx on public.test_entries(project_id);
create index if not exists test_entries_record_id_idx on public.test_entries(record_id);
create index if not exists test_entries_building_idx on public.test_entries(project_id, building);

alter table public.team_members enable row level security;
alter table public.projects enable row level security;
alter table public.test_entries enable row level security;

drop policy if exists "members can read own membership" on public.team_members;
create policy "members can read own membership" on public.team_members for select to authenticated
using (user_id = auth.uid() or public.fibercheck_is_admin());
drop policy if exists "admins manage membership" on public.team_members;
create policy "admins manage membership" on public.team_members for all to authenticated
using (public.fibercheck_is_admin()) with check (public.fibercheck_is_admin());

drop policy if exists "team can read projects" on public.projects;
create policy "team can read projects" on public.projects for select to authenticated using (public.fibercheck_is_member());
drop policy if exists "team can add projects" on public.projects;
create policy "team can add projects" on public.projects for insert to authenticated with check (public.fibercheck_is_member());
drop policy if exists "team can update projects" on public.projects;
create policy "team can update projects" on public.projects for update to authenticated using (public.fibercheck_is_member()) with check (public.fibercheck_is_member());
drop policy if exists "team can delete projects" on public.projects;
create policy "team can delete projects" on public.projects for delete to authenticated using (public.fibercheck_is_member());

drop policy if exists "team can read test entries" on public.test_entries;
create policy "team can read test entries" on public.test_entries for select to authenticated using (public.fibercheck_is_member());
drop policy if exists "team can add test entries" on public.test_entries;
create policy "team can add test entries" on public.test_entries for insert to authenticated with check (public.fibercheck_is_member());
drop policy if exists "team can update test entries" on public.test_entries;
create policy "team can update test entries" on public.test_entries for update to authenticated using (public.fibercheck_is_member()) with check (public.fibercheck_is_member());
drop policy if exists "team can delete test entries" on public.test_entries;
create policy "team can delete test entries" on public.test_entries for delete to authenticated using (public.fibercheck_is_member());

grant select, insert, update, delete on public.team_members, public.projects, public.test_entries to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fibercheck-photos', 'fibercheck-photos', false, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = false, file_size_limit = 10485760,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "team read inspection photos" on storage.objects;
create policy "team read inspection photos" on storage.objects for select to authenticated
using (bucket_id = 'fibercheck-photos' and public.fibercheck_is_member());
drop policy if exists "team upload inspection photos" on storage.objects;
create policy "team upload inspection photos" on storage.objects for insert to authenticated
with check (bucket_id = 'fibercheck-photos' and public.fibercheck_is_member());
drop policy if exists "team update inspection photos" on storage.objects;
create policy "team update inspection photos" on storage.objects for update to authenticated
using (bucket_id = 'fibercheck-photos' and public.fibercheck_is_member())
with check (bucket_id = 'fibercheck-photos' and public.fibercheck_is_member());
drop policy if exists "team delete inspection photos" on storage.objects;
create policy "team delete inspection photos" on storage.objects for delete to authenticated
using (bucket_id = 'fibercheck-photos' and public.fibercheck_is_member());

-- Enable database change notifications for the app's live refresh.
do $$ begin
  alter publication supabase_realtime add table public.projects;
exception when duplicate_object then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.test_entries;
exception when duplicate_object then null; end $$;

-- After creating your first Auth user, bootstrap them as admin by replacing the email below:
-- insert into public.team_members (user_id, role)
-- select id, 'admin' from auth.users where email = 'admin@company.com';
