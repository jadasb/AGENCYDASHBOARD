-- =============================================================================
-- 0200 Identity, workspaces, departments and the active-workspace safeguard
-- 07_DATABASE_AND_DATA_MODEL.md §2, §4.1, §5
-- =============================================================================

-- Internal helpers live in a schema that the Data API does not expose.
create schema if not exists private;
grant usage on schema private to authenticated;

-- Soft-delete visibility. Postgres checks an UPDATE's new row against SELECT
-- policies, so a plain "deleted_at is null" filter would block soft deletes.
-- A row stays visible only inside the transaction that deleted it (deleted_at
-- equals that transaction's now()); from the next request on it is hidden.
-- Plain SQL with no search_path so the planner can inline it.
create or replace function private.live(p_deleted_at timestamptz)
returns boolean language sql stable
as $$ select $1 is null or $1 = pg_catalog.now() $$;
grant execute on function private.live(timestamptz) to authenticated;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table public.profiles (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '',
  avatar_url   text,
  user_kind    public.user_kind not null default 'internal',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table public.workspaces (
  id            uuid primary key default gen_random_uuid(),
  kind          public.workspace_kind not null,
  name          text not null,
  owner_user_id uuid not null references auth.users (id),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  unique (id, kind)
);

create table public.workspace_members (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  user_id      uuid not null references auth.users (id),
  role         public.member_role not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  unique (workspace_id, user_id)
);

create table public.departments (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  name         text not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  unique (id, workspace_id),
  unique (workspace_id, name)
);

create table public.department_members (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null,
  department_id uuid not null,
  user_id       uuid not null references auth.users (id),
  is_lead       boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  foreign key (department_id, workspace_id) references public.departments (id, workspace_id),
  unique (department_id, user_id)
);

create table public.session_contexts (
  session_id          uuid primary key,
  user_id             uuid not null references auth.users (id) on delete cascade,
  active_workspace_id uuid not null references public.workspaces (id),
  updated_at          timestamptz not null default now()
);

create index on public.workspace_members (user_id) where deleted_at is null;
create index on public.department_members (user_id) where deleted_at is null;

create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger workspaces_updated_at before update on public.workspaces
  for each row execute function public.set_updated_at();
create trigger workspace_members_updated_at before update on public.workspace_members
  for each row execute function public.set_updated_at();
create trigger departments_updated_at before update on public.departments
  for each row execute function public.set_updated_at();
create trigger department_members_updated_at before update on public.department_members
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Workspace-kind guard. Usage: trigger ... execute function
--   private.enforce_workspace_kind('agency' | 'personal')
-- Stops agency rows being written into the personal workspace and vice versa.
-- ---------------------------------------------------------------------------
create or replace function private.enforce_workspace_kind()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind public.workspace_kind;
begin
  select w.kind into v_kind from public.workspaces w where w.id = new.workspace_id;
  if v_kind is null or v_kind::text <> tg_argv[0] then
    raise exception '% rows must belong to a % workspace', tg_table_name, tg_argv[0]
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

-- A personal workspace has exactly one member, the owner, with role 'owner'.
-- Agency workspaces never use the 'owner' role (the owner is a 'founder' there).
create or replace function private.enforce_member_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ws public.workspaces;
begin
  select * into v_ws from public.workspaces w where w.id = new.workspace_id;
  if v_ws.kind = 'personal' then
    if new.role <> 'owner' or new.user_id <> v_ws.owner_user_id then
      raise exception 'a personal workspace allows only its owner, with role owner'
        using errcode = 'check_violation';
    end if;
  elsif new.role = 'owner' then
    raise exception 'role owner is only valid in a personal workspace'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

create trigger workspace_members_role_guard
  before insert or update on public.workspace_members
  for each row execute function private.enforce_member_role();

create trigger departments_kind_guard before insert or update on public.departments
  for each row execute function private.enforce_workspace_kind('agency');

-- ---------------------------------------------------------------------------
-- Helper functions used by RLS. SECURITY DEFINER so they can read membership
-- tables without recursive policy evaluation; STABLE; fixed search_path.
-- ---------------------------------------------------------------------------

-- Session id from the Supabase JWT.
create or replace function private.jwt_session_id()
returns uuid
language sql
stable
set search_path = ''
as $$
  select nullif(coalesce(
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'session_id',
    ''), '')::uuid;
$$;

-- The workspace this session is currently in, provided the user is still an
-- active member of it. NULL means "no workspace" and every policy returns nothing.
create or replace function private.active_ws()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select sc.active_workspace_id
  from public.session_contexts sc
  join public.workspace_members m
    on m.workspace_id = sc.active_workspace_id
   and m.user_id = sc.user_id
   and m.deleted_at is null
  join public.workspaces w
    on w.id = sc.active_workspace_id
   and w.deleted_at is null
  where sc.session_id = private.jwt_session_id()
    and sc.user_id = auth.uid();
$$;

create or replace function private.is_member(p_ws uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.workspace_members m
    where m.workspace_id = p_ws and m.user_id = auth.uid() and m.deleted_at is null);
$$;

create or replace function private.role_in(p_ws uuid)
returns public.member_role
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.workspace_members m
  where m.workspace_id = p_ws and m.user_id = auth.uid() and m.deleted_at is null;
$$;

-- True only when p_ws is the active workspace for this session.
create or replace function private.in_ctx(p_ws uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_ws is not null and p_ws = private.active_ws();
$$;

create or replace function private.is_founder(p_ws uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.in_ctx(p_ws) and coalesce(private.role_in(p_ws) = 'founder', false);
$$;

create or replace function private.is_personal_owner(p_ws uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.in_ctx(p_ws) and coalesce(private.role_in(p_ws) = 'owner', false);
$$;

-- Departments the current user leads, in the active workspace.
create or replace function private.led_departments()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select dm.department_id
  from public.department_members dm
  where dm.user_id = auth.uid()
    and dm.is_lead
    and dm.deleted_at is null
    and dm.workspace_id = private.active_ws();
$$;

-- ---------------------------------------------------------------------------
-- RLS on identity tables
-- ---------------------------------------------------------------------------
alter table public.profiles           enable row level security;
alter table public.workspaces         enable row level security;
alter table public.workspace_members  enable row level security;
alter table public.departments        enable row level security;
alter table public.department_members enable row level security;
alter table public.session_contexts   enable row level security;

-- Profiles: you can read your own, plus people who share your active workspace.
create policy profiles_select on public.profiles for select to authenticated using (
  user_id = auth.uid()
  or exists (
    select 1 from public.workspace_members m
    where m.user_id = profiles.user_id
      and m.deleted_at is null
      and private.in_ctx(m.workspace_id)));
create policy profiles_update_own on public.profiles for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Workspaces: every workspace you belong to is listed (needed for the switcher);
-- only names and kinds are exposed here, no workspace data.
create policy workspaces_select on public.workspaces for select to authenticated using (
  private.live(deleted_at) and private.is_member(id));
create policy workspaces_update on public.workspaces for update to authenticated
  using (private.is_founder(id) or private.is_personal_owner(id))
  with check (private.is_founder(id) or private.is_personal_owner(id));

-- Membership: visible inside the active workspace; managed by founders only.
create policy workspace_members_select on public.workspace_members for select to authenticated using (
  private.live(deleted_at) and (user_id = auth.uid() or private.in_ctx(workspace_id)));
create policy workspace_members_insert on public.workspace_members for insert to authenticated
  with check (private.is_founder(workspace_id));
create policy workspace_members_update on public.workspace_members for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

create policy departments_select on public.departments for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id));
create policy departments_write on public.departments for insert to authenticated
  with check (private.is_founder(workspace_id));
create policy departments_update on public.departments for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

create policy department_members_select on public.department_members for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id));
create policy department_members_insert on public.department_members for insert to authenticated
  with check (private.is_founder(workspace_id));
create policy department_members_update on public.department_members for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

-- Session contexts: readable by their owner; written only via switch_workspace().
create policy session_contexts_select on public.session_contexts for select to authenticated using (
  user_id = auth.uid());
