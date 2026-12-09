-- =============================================================================
-- 0700 Personal workspace (JA WAR ROOM HQ) and one-way agency -> personal sharing
-- 07_DATABASE_AND_DATA_MODEL.md §4.7, §6
-- Personal tables are minimal placeholders until the personal module discovery;
-- every one is owner-only, in personal context only.
-- =============================================================================

create table public.personal_tasks (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  title text not null, status text not null default 'todo', priority text, due_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.personal_events (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  title text not null, starts_at timestamptz not null, ends_at timestamptz, location text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.notes (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  title text not null default '', body text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.goals (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  title text not null, target_date date, status text not null default 'active', details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.fin_accounts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  name text not null, kind text, currency text not null default 'AED',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  unique (id, workspace_id));

create table public.fin_transactions (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  account_id uuid not null,
  occurred_on date not null, description text, category text, amount numeric(14, 2) not null, currency text not null default 'AED',
  source text not null default 'manual',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  foreign key (account_id, workspace_id) references public.fin_accounts (id, workspace_id));

create table public.investments (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  symbol text, name text not null, quantity numeric, cost_basis numeric(14, 2), currency text not null default 'AED',
  source text not null default 'manual',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.net_worth_snapshots (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  as_of date not null, total numeric(14, 2) not null, currency text not null default 'AED', breakdown jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.health_logs (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  logged_on date not null, metric text not null, value numeric, unit text, source text not null default 'manual',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.trips (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  title text not null, starts_on date, ends_on date, destination text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  unique (id, workspace_id));

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  trip_id uuid,
  kind text not null, reference text, starts_at timestamptz, details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  foreign key (trip_id, workspace_id) references public.trips (id, workspace_id));

-- ---------------------------------------------------------------------------
-- Sharing. share_rules live in the personal workspace (the owner controls them
-- from there); shared_items hold ONLY the allowed fields, as copies.
-- ---------------------------------------------------------------------------
create table public.share_rules (
  id                  uuid primary key default gen_random_uuid(),
  workspace_id        uuid not null references public.workspaces (id),  -- personal workspace
  agency_workspace_id uuid not null,
  agency_kind         public.workspace_kind not null default 'agency' check (agency_kind = 'agency'),
  kind                public.share_kind not null,
  enabled             boolean not null default false,
  created_by          uuid not null references auth.users (id) default auth.uid(),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  foreign key (agency_workspace_id, agency_kind) references public.workspaces (id, kind),
  unique (workspace_id, agency_workspace_id, kind)
);

create table public.shared_items (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),  -- personal workspace
  rule_id      uuid not null references public.share_rules (id) on delete cascade,
  kind         public.share_kind not null,
  source_ref   uuid,          -- opaque id of the source row; never dereferenced from personal
  title        text,
  due_at       timestamptz,
  starts_at    timestamptz,
  priority     text,
  amount       numeric(14, 2),
  period       text,
  synced_at    timestamptz not null default now(),
  unique (rule_id, source_ref, period)
);

do $$
declare t text;
begin
  foreach t in array array['personal_tasks','personal_events','notes','goals','fin_accounts','fin_transactions',
                           'investments','net_worth_snapshots','health_logs','trips','bookings'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_updated_at', t);
    execute format('create trigger %I before insert or update on public.%I for each row execute function private.enforce_workspace_kind(''personal'')', t || '_kind_guard', t);
    execute format('alter table public.%I enable row level security', t);
    execute format($p$create policy %I on public.%I for select to authenticated
                     using (private.live(deleted_at) and private.is_personal_owner(workspace_id))$p$, t || '_owner_select', t);
    execute format($p$create policy %I on public.%I for insert to authenticated
                     with check (private.is_personal_owner(workspace_id))$p$, t || '_owner_insert', t);
    execute format($p$create policy %I on public.%I for update to authenticated
                     using (deleted_at is null and private.is_personal_owner(workspace_id))
                     with check (private.is_personal_owner(workspace_id))$p$, t || '_owner_update', t);
  end loop;
end $$;

create trigger share_rules_updated_at before update on public.share_rules
  for each row execute function public.set_updated_at();
create trigger share_rules_kind_guard before insert or update on public.share_rules
  for each row execute function private.enforce_workspace_kind('personal');
create trigger shared_items_kind_guard before insert or update on public.shared_items
  for each row execute function private.enforce_workspace_kind('personal');
create trigger share_rules_audit after insert or update on public.share_rules
  for each row execute function private.audit_row_change();

alter table public.share_rules  enable row level security;
alter table public.shared_items enable row level security;

-- The owner manages rules for agency workspaces they belong to.
create policy share_rules_select on public.share_rules for select to authenticated using (
  private.is_personal_owner(workspace_id));
create policy share_rules_insert on public.share_rules for insert to authenticated with check (
  private.is_personal_owner(workspace_id) and private.is_member(agency_workspace_id));
create policy share_rules_update on public.share_rules for update to authenticated
  using (private.is_personal_owner(workspace_id))
  with check (private.is_personal_owner(workspace_id) and private.is_member(agency_workspace_id));

-- Copies are read-only for the owner; written only by refresh_shared_items().
create policy shared_items_select on public.shared_items for select to authenticated using (
  private.is_personal_owner(workspace_id));

-- ---------------------------------------------------------------------------
-- refresh_shared_items: copies allowed fields only. Called by the owner from
-- the personal workspace (or by a scheduled server job on their behalf).
--   my_tasks        -> title, due date, priority of agency tasks assigned to the owner
--   headline_totals -> one revenue number per month, no client names or lines
--   my_meetings     -> not yet sourced (no meetings table until the calendar integration)
-- Disabled rules have their copies removed.
-- ---------------------------------------------------------------------------
create or replace function public.refresh_shared_items()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_personal uuid := private.active_ws();
  v_owner    uuid := auth.uid();
  v_rule     public.share_rules;
  v_count    int := 0;
  v_n        int;
begin
  if not private.is_personal_owner(v_personal) then
    raise exception 'run this from your personal workspace' using errcode = 'insufficient_privilege';
  end if;

  delete from public.shared_items si
   using public.share_rules r
   where si.rule_id = r.id and r.workspace_id = v_personal and not r.enabled;

  for v_rule in
    select * from public.share_rules r
    where r.workspace_id = v_personal and r.enabled
      and exists (select 1 from public.workspace_members m
                  where m.workspace_id = r.agency_workspace_id and m.user_id = v_owner and m.deleted_at is null)
  loop
    delete from public.shared_items where rule_id = v_rule.id;

    if v_rule.kind = 'my_tasks' then
      insert into public.shared_items (workspace_id, rule_id, kind, source_ref, title, due_at, priority)
      select v_personal, v_rule.id, 'my_tasks', t.id, t.title, t.due_at, t.priority
      from public.tasks t
      join public.task_assignees ta on ta.task_id = t.id and ta.user_id = v_owner and ta.deleted_at is null
      where t.workspace_id = v_rule.agency_workspace_id and t.deleted_at is null;
      get diagnostics v_n = row_count;

    elsif v_rule.kind = 'headline_totals' then
      -- Only a founder may export totals.
      if exists (select 1 from public.workspace_members m
                 where m.workspace_id = v_rule.agency_workspace_id and m.user_id = v_owner
                   and m.role = 'founder' and m.deleted_at is null) then
        insert into public.shared_items (workspace_id, rule_id, kind, title, amount, period)
        select v_personal, v_rule.id, 'headline_totals', 'Revenue', sum(f.amount), to_char(f.date, 'YYYY-MM')
        from public.finance_entries f
        where f.workspace_id = v_rule.agency_workspace_id and f.kind = 'revenue' and f.deleted_at is null
        group by to_char(f.date, 'YYYY-MM');
        get diagnostics v_n = row_count;
      else
        v_n := 0;
      end if;
    else
      v_n := 0;
    end if;

    v_count := v_count + v_n;
    insert into public.audit_events (workspace_id, actor_user_id, action, target_type, target_id, metadata)
    values (v_personal, v_owner, 'share_refresh', 'share_rule', v_rule.id,
            jsonb_build_object('kind', v_rule.kind, 'rows', v_n));
  end loop;

  return v_count;
end;
$$;
revoke all on function public.refresh_shared_items() from public, anon;
grant execute on function public.refresh_shared_items() to authenticated;
