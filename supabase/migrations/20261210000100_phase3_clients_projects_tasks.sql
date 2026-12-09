-- =============================================================================
-- 1000 Phase 3, slice 1: clients, projects, tasks
-- Owner decisions (2026-12-09):
--   client fields: engagement type, services bought, contacts, start date, notes
--   client status: pipeline, onboard, active, paused, offboard, ended
--   project status: briefing, active, on hold, completed
--   task status: to do, in progress, review, done (+ blocked flag)
--   task priority: low, normal, high, urgent
--   permissions: founders do everything; department leads create projects and
--   assign tasks for their department's clients; members update their own tasks
--   only (status and blocked), never deadlines or assignees.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Clients
-- ---------------------------------------------------------------------------
alter table public.clients
  add column engagement_type text,
  add column start_date      date,
  add column notes           text,
  add constraint clients_status_check
    check (status in ('pipeline', 'onboard', 'active', 'paused', 'offboard', 'ended')),
  add constraint clients_engagement_type_check
    check (engagement_type is null or engagement_type in ('retainer', 'project'));

alter table public.client_contacts
  add column title text,
  add column phone text;

-- Services each client buys (from the workspace's service list).
create table public.client_services (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  service_id   uuid not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (service_id, workspace_id) references public.services (id, workspace_id)
);
create unique index client_services_live_unique on public.client_services (client_id, service_id)
  where deleted_at is null;

create trigger client_services_updated_at before update on public.client_services
  for each row execute function public.set_updated_at();
create trigger client_services_kind_guard before insert or update on public.client_services
  for each row execute function private.enforce_workspace_kind('agency');

alter table public.client_services enable row level security;
create policy client_services_select on public.client_services for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id) and private.can_see_client(client_id));
create policy client_services_insert on public.client_services for insert to authenticated with check (
  private.in_ctx(workspace_id) and private.can_lead_client(client_id));
create policy client_services_update on public.client_services for update to authenticated
  using (deleted_at is null and private.can_lead_client(client_id))
  with check (private.can_lead_client(client_id));
grant select, insert, update on public.client_services to authenticated;

-- ---------------------------------------------------------------------------
-- Projects
-- ---------------------------------------------------------------------------
alter table public.projects alter column status set default 'briefing';
alter table public.projects
  add column description text,
  add constraint projects_status_check
    check (status in ('briefing', 'active', 'on_hold', 'completed'));

-- ---------------------------------------------------------------------------
-- Tasks
-- ---------------------------------------------------------------------------
update public.tasks set priority = 'normal' where priority is null;
alter table public.tasks alter column priority set default 'normal';
alter table public.tasks alter column priority set not null;
alter table public.tasks
  add column description  text,
  add column blocked      boolean not null default false,
  add column completed_at timestamptz,
  add constraint tasks_status_check   check (status in ('todo', 'in_progress', 'review', 'done')),
  add constraint tasks_priority_check check (priority in ('low', 'normal', 'high', 'urgent'));

create index on public.tasks (client_id) where deleted_at is null;
create index on public.tasks (due_at) where deleted_at is null and status <> 'done';

-- Assignees who don't lead the client may change only status and blocked.
-- completed_at follows status. Database roles with no signed-in user
-- (migrations, sync jobs) are not restricted here.
create or replace function private.guard_task_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'done' and old.status <> 'done' then
    new.completed_at := now();
  elsif new.status <> 'done' then
    new.completed_at := null;
  end if;

  if auth.uid() is null or private.can_lead_client(old.client_id) then
    return new;
  end if;

  if (new.title, new.description, new.priority, new.due_at, new.project_id, new.service_id,
      new.client_id, new.workspace_id, new.stage, new.deleted_at, new.created_by)
     is distinct from
     (old.title, old.description, old.priority, old.due_at, old.project_id, old.service_id,
      old.client_id, old.workspace_id, old.stage, old.deleted_at, old.created_by) then
    raise exception 'only status and blocked can be changed on a task assigned to you'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger tasks_guard_update before update on public.tasks
  for each row execute function private.guard_task_update();

-- Replace the Phase 1 task policies with the owner's rules.
drop policy tasks_insert on public.tasks;
drop policy tasks_update on public.tasks;
create policy tasks_insert on public.tasks for insert to authenticated with check (
  private.in_ctx(workspace_id) and private.can_lead_client(client_id));
create policy tasks_update on public.tasks for update to authenticated
  using (deleted_at is null and (private.can_lead_client(client_id) or private.is_task_assignee(id)))
  with check (private.can_lead_client(client_id) or private.is_task_assignee(id));

drop policy task_assignees_insert on public.task_assignees;
drop policy task_assignees_update on public.task_assignees;
create policy task_assignees_insert on public.task_assignees for insert to authenticated with check (
  exists (select 1 from public.tasks t where t.id = task_id and private.can_lead_client(t.client_id)));
create policy task_assignees_update on public.task_assignees for update to authenticated
  using (exists (select 1 from public.tasks t where t.id = task_id and private.can_lead_client(t.client_id)))
  with check (exists (select 1 from public.tasks t where t.id = task_id and private.can_lead_client(t.client_id)));

-- Assignments are manual and sensitive: keep a trail.
create trigger task_assignees_audit after insert or update on public.task_assignees
  for each row execute function private.audit_row_change();

-- ---------------------------------------------------------------------------
-- People picker: active agency members the caller may assign or staff.
-- Founders see everyone; leads see members of the departments they lead.
-- ---------------------------------------------------------------------------
create or replace function public.assignable_people()
returns table (user_id uuid, display_name text, role text)
language sql
stable
security definer
set search_path = ''
as $$
  select distinct m.user_id,
         coalesce(nullif(p.display_name, ''), split_part(u.email, '@', 1)) as display_name,
         m.role::text
  from public.workspace_members m
  join auth.users u on u.id = m.user_id
  left join public.profiles p on p.user_id = m.user_id
  where m.workspace_id = private.active_ws()
    and m.deleted_at is null
    and (private.is_founder(m.workspace_id)
         or m.user_id = auth.uid()
         or exists (select 1 from public.department_members dm
                    where dm.user_id = m.user_id and dm.deleted_at is null
                      and dm.department_id in (select private.led_departments())));
$$;
revoke all on function public.assignable_people() from public, anon;
grant execute on function public.assignable_people() to authenticated;
