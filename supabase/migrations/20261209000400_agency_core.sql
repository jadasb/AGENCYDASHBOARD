-- =============================================================================
-- 0400 Agency core: clients, contacts, services, projects, tasks, CRM
-- 07_DATABASE_AND_DATA_MODEL.md §4.2, §5, §10
-- =============================================================================

create table public.clients (
  id               uuid primary key default gen_random_uuid(),
  workspace_id     uuid not null references public.workspaces (id),
  department_id    uuid not null,
  name             text not null,
  status           text not null default 'active',
  storage_provider public.storage_provider,
  storage_root_ref text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  deleted_at       timestamptz,
  foreign key (department_id, workspace_id) references public.departments (id, workspace_id),
  unique (id, workspace_id)
);

create table public.client_contacts (
  id             uuid primary key default gen_random_uuid(),
  workspace_id   uuid not null,
  client_id      uuid not null,
  user_id        uuid references auth.users (id),
  name           text not null,
  email          text,
  portal_enabled boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  unique (id, client_id)
);

create table public.services (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  key          text not null,
  name         text not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  unique (id, workspace_id),
  unique (workspace_id, key)
);

create table public.projects (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null,
  client_id     uuid not null,
  service_id    uuid,
  department_id uuid,
  name          text not null,
  status        text not null default 'active',
  start_date    date,
  due_date      date,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (service_id, workspace_id) references public.services (id, workspace_id),
  foreign key (department_id, workspace_id) references public.departments (id, workspace_id),
  unique (id, workspace_id, client_id)
);

create table public.project_members (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  project_id   uuid not null,
  user_id      uuid not null references auth.users (id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (project_id, workspace_id, client_id) references public.projects (id, workspace_id, client_id),
  unique (project_id, user_id)
);

create table public.tasks (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  project_id   uuid,
  service_id   uuid,
  title        text not null,
  status       text not null default 'todo',
  stage        text,
  priority     text,
  due_at       timestamptz,
  created_by   uuid references auth.users (id) default auth.uid(),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (project_id, workspace_id, client_id) references public.projects (id, workspace_id, client_id),
  foreign key (service_id, workspace_id) references public.services (id, workspace_id),
  constraint tasks_project_or_service check (project_id is not null or service_id is not null),
  unique (id, workspace_id)
);

create table public.task_assignees (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  task_id      uuid not null,
  user_id      uuid not null references auth.users (id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (task_id, workspace_id) references public.tasks (id, workspace_id),
  unique (task_id, user_id)
);

create table public.crm_contacts (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  client_id    uuid,
  name         text not null,
  email        text,
  company      text,
  notes        text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  unique (id, workspace_id)
);

create table public.crm_deals (
  id             uuid primary key default gen_random_uuid(),
  workspace_id   uuid not null references public.workspaces (id),
  client_id      uuid,
  crm_contact_id uuid,
  title          text not null,
  stage          text not null default 'lead',
  value          numeric(14, 2),
  currency       text,
  expected_close date,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (crm_contact_id, workspace_id) references public.crm_contacts (id, workspace_id)
);

create index on public.clients (workspace_id, department_id) where deleted_at is null;
create index on public.projects (client_id) where deleted_at is null;
create index on public.project_members (user_id) where deleted_at is null;
create index on public.tasks (project_id) where deleted_at is null;
create index on public.task_assignees (user_id) where deleted_at is null;

do $$
declare t text;
begin
  foreach t in array array['clients','client_contacts','services','projects','project_members',
                           'tasks','task_assignees','crm_contacts','crm_deals'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_updated_at', t);
    execute format('create trigger %I before insert or update on public.%I for each row execute function private.enforce_workspace_kind(''agency'')', t || '_kind_guard', t);
  end loop;
end $$;

create trigger project_members_audit after insert or update on public.project_members
  for each row execute function private.audit_row_change();

-- ---------------------------------------------------------------------------
-- Access helpers (all include the active-workspace check)
-- ---------------------------------------------------------------------------

-- Founder, or a lead of the department that owns the client.
create or replace function private.can_lead_client(p_client uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.clients c
    where c.id = p_client
      and c.deleted_at is null
      and private.in_ctx(c.workspace_id)
      and (private.is_founder(c.workspace_id)
           or c.department_id in (select private.led_departments())));
$$;

-- Founders and the client's leads, plus anyone staffed on one of its projects.
create or replace function private.can_see_client(p_client uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.can_lead_client(p_client)
      or exists (
        select 1 from public.project_members pm
        join public.projects p on p.id = pm.project_id and p.deleted_at is null
        where pm.client_id = p_client
          and pm.user_id = auth.uid()
          and pm.deleted_at is null
          and private.in_ctx(pm.workspace_id));
$$;

-- Founders: all; leads: their departments' clients' projects and projects they
-- are on; members: projects they are on (whole project).
create or replace function private.can_see_project(p_project uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.projects p
    where p.id = p_project
      and p.deleted_at is null
      and private.in_ctx(p.workspace_id)
      and (private.can_lead_client(p.client_id)
           or exists (
             select 1 from public.project_members pm
             where pm.project_id = p.id and pm.user_id = auth.uid() and pm.deleted_at is null)));
$$;

create or replace function private.is_task_assignee(p_task uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.task_assignees ta
    where ta.task_id = p_task and ta.user_id = auth.uid() and ta.deleted_at is null
      and private.in_ctx(ta.workspace_id));
$$;

create or replace function private.can_see_task(p_task uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.tasks t
    where t.id = p_task
      and t.deleted_at is null
      and private.in_ctx(t.workspace_id)
      and (private.can_lead_client(t.client_id)
           or (t.project_id is not null and private.can_see_project(t.project_id))
           or private.is_task_assignee(t.id)));
$$;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.clients         enable row level security;
alter table public.client_contacts enable row level security;
alter table public.services        enable row level security;
alter table public.projects        enable row level security;
alter table public.project_members enable row level security;
alter table public.tasks           enable row level security;
alter table public.task_assignees  enable row level security;
alter table public.crm_contacts    enable row level security;
alter table public.crm_deals       enable row level security;

-- Clients
create policy clients_select on public.clients for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id) and private.can_see_client(id));
create policy clients_insert on public.clients for insert to authenticated with check (
  private.is_founder(workspace_id));
create policy clients_update on public.clients for update to authenticated
  using (deleted_at is null and private.can_lead_client(id))
  with check (private.is_founder(workspace_id)
              or (private.can_lead_client(id) and department_id in (select private.led_departments())));

-- Client contacts: same visibility as leading the client (portal later).
create policy client_contacts_select on public.client_contacts for select to authenticated using (
  private.live(deleted_at) and private.can_lead_client(client_id));
create policy client_contacts_insert on public.client_contacts for insert to authenticated with check (
  private.can_lead_client(client_id));
create policy client_contacts_update on public.client_contacts for update to authenticated
  using (deleted_at is null and private.can_lead_client(client_id))
  with check (private.can_lead_client(client_id));

-- Services: everyone in the agency reads; founders manage.
create policy services_select on public.services for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id));
create policy services_insert on public.services for insert to authenticated with check (
  private.is_founder(workspace_id));
create policy services_update on public.services for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

-- Projects
create policy projects_select on public.projects for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id) and private.can_see_project(id));
create policy projects_insert on public.projects for insert to authenticated with check (
  private.can_lead_client(client_id));
create policy projects_update on public.projects for update to authenticated
  using (deleted_at is null and private.can_lead_client(client_id))
  with check (private.can_lead_client(client_id));

-- Project staffing: visible to anyone who can see the project; leads manage.
create policy project_members_select on public.project_members for select to authenticated using (
  private.live(deleted_at) and private.can_see_project(project_id));
create policy project_members_insert on public.project_members for insert to authenticated with check (
  private.can_lead_client(client_id));
create policy project_members_update on public.project_members for update to authenticated
  using (private.can_lead_client(client_id)) with check (private.can_lead_client(client_id));

-- Tasks: members on a project can create and update its tasks (whole project).
create policy tasks_select on public.tasks for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id) and private.can_see_task(id));
create policy tasks_insert on public.tasks for insert to authenticated with check (
  private.in_ctx(workspace_id)
  and (private.can_lead_client(client_id)
       or (project_id is not null and private.can_see_project(project_id))));
create policy tasks_update on public.tasks for update to authenticated
  using (deleted_at is null and private.can_see_task(id))
  with check (private.can_lead_client(client_id)
              or (project_id is not null and private.can_see_project(project_id))
              or private.is_task_assignee(id));

-- Assignments are manual: leads (for their clients) and project members.
create policy task_assignees_select on public.task_assignees for select to authenticated using (
  private.live(deleted_at) and private.can_see_task(task_id));
create policy task_assignees_insert on public.task_assignees for insert to authenticated with check (
  exists (select 1 from public.tasks t
          where t.id = task_id
            and (private.can_lead_client(t.client_id)
                 or (t.project_id is not null and private.can_see_project(t.project_id)))));
create policy task_assignees_update on public.task_assignees for update to authenticated
  using (private.can_see_task(task_id)) with check (private.can_see_task(task_id));

-- CRM pipeline: founders only (owner decision 3).
create policy crm_contacts_all on public.crm_contacts for all to authenticated
  using (private.live(deleted_at) and private.is_founder(workspace_id))
  with check (private.is_founder(workspace_id));
create policy crm_deals_all on public.crm_deals for all to authenticated
  using (private.live(deleted_at) and private.is_founder(workspace_id))
  with check (private.is_founder(workspace_id));
