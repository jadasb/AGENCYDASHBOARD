-- =============================================================================
-- 0500 Production, content, approvals, reporting
-- 07_DATABASE_AND_DATA_MODEL.md §4.3, §4.4
-- =============================================================================

-- Editable list of content stages (seeded with the 14 confirmed stages).
create table public.content_stages (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  key          text not null,
  label        text not null,
  position     int  not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (workspace_id, key)
);

create table public.content_items (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null,
  client_id     uuid not null,
  project_id    uuid not null,
  title         text not null,
  platform      text,
  scheduled_for timestamptz,
  stage         text not null default 'brief',
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  foreign key (project_id, workspace_id, client_id) references public.projects (id, workspace_id, client_id),
  foreign key (workspace_id, stage) references public.content_stages (workspace_id, key) on update cascade,
  unique (id, workspace_id, client_id)
);

create table public.content_versions (
  id              uuid primary key default gen_random_uuid(),
  workspace_id    uuid not null,
  client_id       uuid not null,
  content_item_id uuid not null,
  version_no      int  not null,
  file_ref_id     uuid,
  caption         text,
  created_by      uuid references auth.users (id) default auth.uid(),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  deleted_at      timestamptz,
  foreign key (content_item_id, workspace_id, client_id) references public.content_items (id, workspace_id, client_id),
  unique (content_item_id, version_no),
  unique (id, workspace_id, client_id)
);

-- Internal only. Never readable by client contacts (no contact policy will ever exist).
create table public.internal_comments (
  id                 uuid primary key default gen_random_uuid(),
  workspace_id       uuid not null,
  client_id          uuid not null,
  content_version_id uuid not null,
  author_id          uuid not null references auth.users (id) default auth.uid(),
  body               text not null,
  timecode_ms        int,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted_at         timestamptz,
  foreign key (content_version_id, workspace_id, client_id) references public.content_versions (id, workspace_id, client_id)
);

-- Client feedback (portal phase). Internal users can read it now.
create table public.client_feedback (
  id                 uuid primary key default gen_random_uuid(),
  workspace_id       uuid not null,
  client_id          uuid not null,
  content_version_id uuid not null,
  contact_id         uuid not null,
  body               text not null,
  timecode_ms        int,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted_at         timestamptz,
  foreign key (content_version_id, workspace_id, client_id) references public.content_versions (id, workspace_id, client_id),
  foreign key (contact_id, client_id) references public.client_contacts (id, client_id)
);

create table public.approvals (
  id                 uuid primary key default gen_random_uuid(),
  workspace_id       uuid not null,
  client_id          uuid not null,
  content_version_id uuid not null,
  decision           public.approval_decision not null,
  decided_by         uuid not null references auth.users (id) default auth.uid(),
  decided_at         timestamptz not null default now(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  foreign key (content_version_id, workspace_id, client_id) references public.content_versions (id, workspace_id, client_id)
);

-- Explicit gate for anything a client could see (portal later).
create table public.client_visibility (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  object_type  text not null,
  object_id    uuid not null,
  visible      boolean not null default false,
  approved_by  uuid references auth.users (id),
  approved_at  timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  unique (object_type, object_id),
  constraint client_visibility_needs_approver check (not visible or (approved_by is not null and approved_at is not null))
);

-- ---------------------------------------------------------------------------
-- Reporting
-- ---------------------------------------------------------------------------
create table public.metric_definitions (
  id                     uuid primary key default gen_random_uuid(),
  workspace_id           uuid not null references public.workspaces (id),
  key                    text not null,
  label                  text not null,
  definition             text,
  client_visible_default boolean not null default false,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  deleted_at             timestamptz,
  unique (workspace_id, key)
);

create table public.analytics_sources (
  id             uuid primary key default gen_random_uuid(),
  workspace_id   uuid not null,
  client_id      uuid not null,
  integration_id uuid,
  platform       text not null,
  account_ref    text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  unique (id, workspace_id, client_id)
);

create table public.metric_snapshots (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  source_id    uuid not null,
  metric_key   text not null,
  period_start date not null,
  period_end   date not null,
  value        numeric not null,
  synced_at    timestamptz not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (source_id, workspace_id, client_id) references public.analytics_sources (id, workspace_id, client_id)
);

-- A report may belong to a project (members of that project can read it) or be
-- client-level (founders and the client's leads only).
create table public.reports (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  project_id   uuid,
  period       text not null,
  title        text,
  body         jsonb not null default '{}'::jsonb,
  status       public.report_status not null default 'draft',
  generated_by public.generated_by not null default 'user',
  approved_by  uuid references auth.users (id),
  approved_at  timestamptz,
  released_by  uuid references auth.users (id),
  released_at  timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (project_id, workspace_id, client_id) references public.projects (id, workspace_id, client_id),
  constraint reports_released_needs_approval check (
    status <> 'released' or (approved_by is not null and released_by is not null))
);

do $$
declare t text;
begin
  foreach t in array array['content_stages','content_items','content_versions','internal_comments',
                           'client_feedback','approvals','client_visibility','metric_definitions',
                           'analytics_sources','metric_snapshots','reports'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_updated_at', t);
    execute format('create trigger %I before insert or update on public.%I for each row execute function private.enforce_workspace_kind(''agency'')', t || '_kind_guard', t);
  end loop;
end $$;

create trigger client_visibility_audit after insert or update on public.client_visibility
  for each row execute function private.audit_row_change();
create trigger reports_audit after insert or update on public.reports
  for each row execute function private.audit_row_change();

-- Approval and release stamps are always the acting user, set by the database.
create or replace function private.stamp_report_status()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status in ('approved', 'released')
     and (tg_op = 'INSERT' or old.status not in ('approved', 'released')) then
    new.approved_by := auth.uid();
    new.approved_at := now();
  end if;
  if new.status = 'released' and (tg_op = 'INSERT' or old.status <> 'released') then
    new.released_by := auth.uid();
    new.released_at := now();
  end if;
  return new;
end;
$$;
create trigger reports_stamp before insert or update on public.reports
  for each row execute function private.stamp_report_status();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.content_stages     enable row level security;
alter table public.content_items      enable row level security;
alter table public.content_versions   enable row level security;
alter table public.internal_comments  enable row level security;
alter table public.client_feedback    enable row level security;
alter table public.approvals          enable row level security;
alter table public.client_visibility  enable row level security;
alter table public.metric_definitions enable row level security;
alter table public.analytics_sources  enable row level security;
alter table public.metric_snapshots   enable row level security;
alter table public.reports            enable row level security;

-- Settings tables: all internal users read; founders manage.
create policy content_stages_select on public.content_stages for select to authenticated using (
  private.in_ctx(workspace_id));
create policy content_stages_insert on public.content_stages for insert to authenticated with check (
  private.is_founder(workspace_id));
create policy content_stages_update on public.content_stages for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

create policy metric_definitions_select on public.metric_definitions for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id));
create policy metric_definitions_insert on public.metric_definitions for insert to authenticated with check (
  private.is_founder(workspace_id));
create policy metric_definitions_update on public.metric_definitions for update to authenticated
  using (private.is_founder(workspace_id)) with check (private.is_founder(workspace_id));

-- Content follows project visibility; anyone on the project can work on it.
create policy content_items_select on public.content_items for select to authenticated using (
  private.live(deleted_at) and private.can_see_project(project_id));
create policy content_items_insert on public.content_items for insert to authenticated with check (
  private.can_see_project(project_id));
create policy content_items_update on public.content_items for update to authenticated
  using (deleted_at is null and private.can_see_project(project_id))
  with check (private.can_see_project(project_id));

create or replace function private.can_see_content_item(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.content_items ci
                 where ci.id = p_item and ci.deleted_at is null
                   and private.can_see_project(ci.project_id));
$$;

create or replace function private.can_see_content_version(p_version uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.content_versions cv
                 where cv.id = p_version and cv.deleted_at is null
                   and private.can_see_content_item(cv.content_item_id));
$$;

create policy content_versions_select on public.content_versions for select to authenticated using (
  private.live(deleted_at) and private.can_see_content_item(content_item_id));
create policy content_versions_insert on public.content_versions for insert to authenticated with check (
  private.can_see_content_item(content_item_id));
create policy content_versions_update on public.content_versions for update to authenticated
  using (deleted_at is null and private.can_see_content_item(content_item_id))
  with check (private.can_see_content_item(content_item_id));

create policy internal_comments_select on public.internal_comments for select to authenticated using (
  private.live(deleted_at) and private.can_see_content_version(content_version_id));
create policy internal_comments_insert on public.internal_comments for insert to authenticated with check (
  author_id = auth.uid() and private.can_see_content_version(content_version_id));
create policy internal_comments_update on public.internal_comments for update to authenticated
  using (deleted_at is null and author_id = auth.uid())
  with check (author_id = auth.uid() and private.can_see_content_version(content_version_id));

-- Client feedback: internal users read; writes arrive with the portal phase.
create policy client_feedback_select on public.client_feedback for select to authenticated using (
  private.live(deleted_at) and private.can_see_content_version(content_version_id));

create policy approvals_select on public.approvals for select to authenticated using (
  private.can_see_content_version(content_version_id));
create policy approvals_insert on public.approvals for insert to authenticated with check (
  decided_by = auth.uid() and private.can_lead_client(client_id)
  and private.can_see_content_version(content_version_id));

create policy client_visibility_select on public.client_visibility for select to authenticated using (
  private.can_lead_client(client_id));
create policy client_visibility_insert on public.client_visibility for insert to authenticated with check (
  private.can_lead_client(client_id) and (not visible or approved_by = auth.uid()));
create policy client_visibility_update on public.client_visibility for update to authenticated
  using (private.can_lead_client(client_id))
  with check (private.can_lead_client(client_id) and (not visible or approved_by = auth.uid()));

-- Analytics: visible with the client; managed by founders and the client's leads.
create policy analytics_sources_select on public.analytics_sources for select to authenticated using (
  private.live(deleted_at) and private.can_see_client(client_id));
create policy analytics_sources_insert on public.analytics_sources for insert to authenticated with check (
  private.can_lead_client(client_id));
create policy analytics_sources_update on public.analytics_sources for update to authenticated
  using (private.can_lead_client(client_id)) with check (private.can_lead_client(client_id));

create policy metric_snapshots_select on public.metric_snapshots for select to authenticated using (
  private.can_see_client(client_id));

-- Reports.
--   Founders and the client's leads: read, draft, approve and release (decision 5).
--   Members: read-only, for reports attached to a project they are on (decision 4).
create policy reports_select on public.reports for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id)
  and (private.can_lead_client(client_id)
       or (project_id is not null and private.can_see_project(project_id))));
create policy reports_insert on public.reports for insert to authenticated with check (
  private.can_lead_client(client_id));
create policy reports_update on public.reports for update to authenticated
  using (deleted_at is null and private.can_lead_client(client_id))
  with check (private.can_lead_client(client_id));
