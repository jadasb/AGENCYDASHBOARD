-- =============================================================================
-- 0600 Finance (founders only), files, integrations, AI agents and approvals
-- 07_DATABASE_AND_DATA_MODEL.md §4.5, §4.6
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Finance. Tracking only: the OS never takes payments.
-- ---------------------------------------------------------------------------
create table public.invoices (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id    uuid not null,
  number       text not null,
  issue_date   date,
  due_date     date,
  amount       numeric(14, 2) not null,
  currency     text not null default 'AED',
  status       public.invoice_status not null default 'draft',
  paid_at      timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  unique (workspace_id, number),
  unique (id, workspace_id)
);

create table public.finance_entries (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  client_id    uuid,
  kind         public.finance_kind not null,
  category     text,
  amount       numeric(14, 2) not null,
  currency     text not null default 'AED',
  date         date not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id)
);

create table public.accounting_links (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  invoice_id   uuid not null,
  provider     text not null,
  external_id  text not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (invoice_id, workspace_id) references public.invoices (id, workspace_id)
);

-- ---------------------------------------------------------------------------
-- Files and documents. file_refs point at Dropbox / Drive; no copies stored.
-- ---------------------------------------------------------------------------
create table public.file_refs (
  id              uuid primary key default gen_random_uuid(),
  workspace_id    uuid not null references public.workspaces (id),
  client_id       uuid,
  provider        public.file_provider not null,
  external_id     text not null,
  path            text,
  permission_meta jsonb not null default '{}'::jsonb,
  revoked_at      timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  deleted_at      timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id)
);

create table public.documents (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  client_id    uuid,
  kind         public.document_kind not null default 'other',
  title        text not null,
  storage_path text not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  -- Objects live at /{workspace_id}/... in a private bucket.
  constraint documents_path_in_workspace check (storage_path like workspace_id::text || '/%')
);

-- Tokens live in Supabase Vault; only the Vault secret id is stored here.
create table public.integrations (
  id              uuid primary key default gen_random_uuid(),
  workspace_id    uuid not null references public.workspaces (id),
  provider        text not null,
  status          public.integration_status not null default 'not_connected',
  scopes          text[] not null default '{}',
  last_sync_at    timestamptz,
  vault_secret_id uuid,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  deleted_at      timestamptz,
  unique (workspace_id, provider)
);

-- ---------------------------------------------------------------------------
-- AI agents. Agents always act on the requesting user's session, so RLS
-- applies to them exactly as to the user; the allowlist narrows further.
-- ---------------------------------------------------------------------------
create table public.ai_agents (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  key          text not null,
  name         text not null,
  purpose      text,
  status       text not null default 'proposed',
  founders_only boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  unique (workspace_id, key),
  unique (id, workspace_id)
);

create table public.ai_agent_tools (
  id                uuid primary key default gen_random_uuid(),
  workspace_id      uuid not null,
  agent_id          uuid not null,
  tool_key          text not null,
  requires_approval boolean not null default true,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  foreign key (agent_id, workspace_id) references public.ai_agents (id, workspace_id),
  unique (agent_id, tool_key)
);

create table public.ai_runs (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  user_id      uuid not null references auth.users (id) default auth.uid(),
  agent_id     uuid not null,
  model        text,
  input        jsonb not null default '{}'::jsonb,
  outcome      jsonb,
  error        text,
  cost_usd     numeric(10, 4),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (agent_id, workspace_id) references public.ai_agents (id, workspace_id)
);

create table public.approval_requests (
  id                 uuid primary key default gen_random_uuid(),
  workspace_id       uuid not null references public.workspaces (id),
  client_id          uuid,
  requested_by_kind  public.requester_kind not null default 'user',
  requested_by_user  uuid not null references auth.users (id) default auth.uid(),
  requested_by_agent uuid,
  action_type        text not null,
  payload            jsonb not null default '{}'::jsonb,
  impact             text,
  status             public.approval_request_status not null default 'pending',
  decided_by         uuid references auth.users (id),
  decided_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (requested_by_agent, workspace_id) references public.ai_agents (id, workspace_id)
);

do $$
declare t text;
begin
  foreach t in array array['invoices','finance_entries','accounting_links','file_refs','documents',
                           'integrations','ai_agents','ai_agent_tools','ai_runs','approval_requests'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_updated_at', t);
  end loop;
  foreach t in array array['invoices','finance_entries','accounting_links'] loop
    execute format('create trigger %I before insert or update on public.%I for each row execute function private.enforce_workspace_kind(''agency'')', t || '_kind_guard', t);
  end loop;
end $$;

create trigger invoices_audit after insert or update on public.invoices
  for each row execute function private.audit_row_change();
create trigger integrations_audit after insert or update on public.integrations
  for each row execute function private.audit_row_change();
create trigger approval_requests_audit after insert or update on public.approval_requests
  for each row execute function private.audit_row_change();
create trigger ai_agent_tools_audit after insert or update on public.ai_agent_tools
  for each row execute function private.audit_row_change();

-- ---------------------------------------------------------------------------
-- invoice_status_v: status only, no amounts (owner decision 6).
-- A definer view (runs as owner, bypassing invoices RLS) with the access rule
-- written into its WHERE clause: founders, plus leads for their clients.
-- ---------------------------------------------------------------------------
create view public.invoice_status_v
with (security_barrier = true)
as
select i.id as invoice_id, i.workspace_id, i.client_id, i.number, i.due_date, i.status
from public.invoices i
where i.deleted_at is null
  and private.in_ctx(i.workspace_id)
  and private.can_lead_client(i.client_id);

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.invoices          enable row level security;
alter table public.finance_entries   enable row level security;
alter table public.accounting_links  enable row level security;
alter table public.file_refs         enable row level security;
alter table public.documents         enable row level security;
alter table public.integrations      enable row level security;
alter table public.ai_agents         enable row level security;
alter table public.ai_agent_tools    enable row level security;
alter table public.ai_runs           enable row level security;
alter table public.approval_requests enable row level security;

-- Finance: founders only (and never in the personal workspace: kind guard).
create policy invoices_all on public.invoices for all to authenticated
  using (private.live(deleted_at) and private.is_founder(workspace_id))
  with check (private.is_founder(workspace_id));
create policy finance_entries_all on public.finance_entries for all to authenticated
  using (private.live(deleted_at) and private.is_founder(workspace_id))
  with check (private.is_founder(workspace_id));
create policy accounting_links_all on public.accounting_links for all to authenticated
  using (private.is_founder(workspace_id))
  with check (private.is_founder(workspace_id));

-- Files: workspace-level rows (no client) are visible to everyone in context
-- (personal: owner only); client rows follow client visibility.
create or replace function private.can_see_scoped(p_ws uuid, p_client uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.in_ctx(p_ws)
     and case when p_client is null then true else private.can_see_client(p_client) end;
$$;

create or replace function private.can_write_scoped(p_ws uuid, p_client uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.in_ctx(p_ws)
     and case
           when p_client is not null then private.can_lead_client(p_client)
           else private.is_founder(p_ws) or private.is_personal_owner(p_ws)
         end;
$$;

create policy file_refs_select on public.file_refs for select to authenticated using (
  private.live(deleted_at) and revoked_at is null and private.can_see_scoped(workspace_id, client_id));
create policy file_refs_insert on public.file_refs for insert to authenticated with check (
  private.can_see_scoped(workspace_id, client_id));
create policy file_refs_update on public.file_refs for update to authenticated
  using (deleted_at is null and private.can_see_scoped(workspace_id, client_id))
  with check (private.can_see_scoped(workspace_id, client_id));

-- Documents (contracts, brand assets): founders and the client's leads.
create policy documents_select on public.documents for select to authenticated using (
  private.live(deleted_at) and private.can_write_scoped(workspace_id, client_id));
create policy documents_insert on public.documents for insert to authenticated with check (
  private.can_write_scoped(workspace_id, client_id));
create policy documents_update on public.documents for update to authenticated
  using (deleted_at is null and private.can_write_scoped(workspace_id, client_id))
  with check (private.can_write_scoped(workspace_id, client_id));

-- Integrations: founders (agency) or owner (personal).
create policy integrations_all on public.integrations for all to authenticated
  using (private.live(deleted_at) and (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id)))
  with check (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));

-- Agents: visible in context; finance agent only to founders.
create policy ai_agents_select on public.ai_agents for select to authenticated using (
  private.live(deleted_at) and private.in_ctx(workspace_id)
  and (not founders_only or private.is_founder(workspace_id)));
create policy ai_agents_write on public.ai_agents for insert to authenticated with check (
  private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));
create policy ai_agents_update on public.ai_agents for update to authenticated
  using (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id))
  with check (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));

create policy ai_agent_tools_select on public.ai_agent_tools for select to authenticated using (
  exists (select 1 from public.ai_agents a where a.id = agent_id));
create policy ai_agent_tools_insert on public.ai_agent_tools for insert to authenticated with check (
  private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));
create policy ai_agent_tools_update on public.ai_agent_tools for update to authenticated
  using (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id))
  with check (private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));

-- Runs: your own runs; founders/owner see all in their workspace.
create policy ai_runs_select on public.ai_runs for select to authenticated using (
  private.in_ctx(workspace_id)
  and (user_id = auth.uid() or private.is_founder(workspace_id) or private.is_personal_owner(workspace_id)));
create policy ai_runs_insert on public.ai_runs for insert to authenticated with check (
  user_id = auth.uid() and private.in_ctx(workspace_id)
  and exists (select 1 from public.ai_agents a where a.id = agent_id));
create policy ai_runs_update on public.ai_runs for update to authenticated
  using (user_id = auth.uid() and private.in_ctx(workspace_id))
  with check (user_id = auth.uid() and private.in_ctx(workspace_id));

-- Approval queue: requester sees own; approvers (founders, or leads for their
-- clients) see and decide. Finance/permission/deletion approvals: founders only,
-- enforced in decide_approval().
create policy approval_requests_select on public.approval_requests for select to authenticated using (
  private.in_ctx(workspace_id)
  and (requested_by_user = auth.uid()
       or private.is_founder(workspace_id)
       or private.is_personal_owner(workspace_id)
       or (client_id is not null and private.can_lead_client(client_id))));
create policy approval_requests_insert on public.approval_requests for insert to authenticated with check (
  requested_by_user = auth.uid() and status = 'pending' and decided_by is null
  and private.in_ctx(workspace_id)
  and (client_id is null or private.can_see_client(client_id)));

-- ---------------------------------------------------------------------------
-- Agent tool gate: the server calls this before executing any agent tool.
-- Returns 'allowed', 'needs_approval' or raises.
-- ---------------------------------------------------------------------------
create or replace function public.check_agent_tool(p_agent_key text, p_tool_key text)
returns text
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_requires boolean;
begin
  -- Runs as the user: ai_agents RLS hides agents outside the active workspace
  -- and founders-only agents from non-founders.
  select t.requires_approval into v_requires
  from public.ai_agents a
  join public.ai_agent_tools t on t.agent_id = a.id
  where a.key = p_agent_key
    and a.workspace_id = private.active_ws()
    and a.status = 'active'
    and t.tool_key = p_tool_key;

  if not found then
    raise exception 'tool % is not allowed for agent %', p_tool_key, p_agent_key
      using errcode = 'insufficient_privilege';
  end if;
  return case when v_requires then 'needs_approval' else 'allowed' end;
end;
$$;
revoke all on function public.check_agent_tool(text, text) from public, anon;
grant execute on function public.check_agent_tool(text, text) to authenticated;

-- Approve or reject a pending request.
create or replace function public.decide_approval(p_request uuid, p_approve boolean)
returns public.approval_request_status
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.approval_requests;
  v_founder_only boolean;
begin
  select * into r from public.approval_requests where id = p_request for update;
  if not found or not private.in_ctx(r.workspace_id) then
    raise exception 'request not found' using errcode = 'no_data_found';
  end if;
  if r.status <> 'pending' then
    raise exception 'request already decided' using errcode = 'check_violation';
  end if;

  v_founder_only := r.action_type like 'finance.%'
                 or r.action_type like 'permission.%'
                 or r.action_type like 'delete.%';

  if not (private.is_founder(r.workspace_id)
          or private.is_personal_owner(r.workspace_id)
          or (not v_founder_only and r.client_id is not null and private.can_lead_client(r.client_id))) then
    raise exception 'not allowed to decide this request' using errcode = 'insufficient_privilege';
  end if;

  update public.approval_requests
     set status = case when p_approve then 'approved'::public.approval_request_status
                       else 'rejected'::public.approval_request_status end,
         decided_by = auth.uid(),
         decided_at = now()
   where id = p_request;

  return case when p_approve then 'approved'::public.approval_request_status
              else 'rejected'::public.approval_request_status end;
end;
$$;
revoke all on function public.decide_approval(uuid, boolean) from public, anon;
grant execute on function public.decide_approval(uuid, boolean) to authenticated;
