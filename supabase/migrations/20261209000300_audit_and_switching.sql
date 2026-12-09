-- =============================================================================
-- 0300 Append-only audit log, generic audit trigger, workspace switching
-- 07_DATABASE_AND_DATA_MODEL.md §2, §4.8
-- =============================================================================

create table public.audit_events (
  id                  uuid primary key default gen_random_uuid(),
  workspace_id        uuid not null references public.workspaces (id),
  actor_user_id       uuid references auth.users (id),
  actor_agent_id      uuid,
  action              text not null,
  target_type         text not null,
  target_id           uuid,
  approval_request_id uuid,
  metadata            jsonb not null default '{}'::jsonb,
  occurred_at         timestamptz not null default now()
);
create index on public.audit_events (workspace_id, occurred_at desc);

alter table public.audit_events enable row level security;

-- Readable by founders (agency) or the owner (personal), in context only.
create policy audit_select on public.audit_events for select to authenticated using (
  private.is_founder(workspace_id) or private.is_personal_owner(workspace_id));

-- Users may only add events about themselves, in their active workspace.
create policy audit_insert on public.audit_events for insert to authenticated with check (
  private.in_ctx(workspace_id) and actor_user_id = auth.uid());

-- Append-only, for every role including the table owner (purge excepted).
create trigger audit_events_append_only
  before update or delete on public.audit_events
  for each row execute function public.forbid_mutation('occurred_at', '12 months');

-- ---------------------------------------------------------------------------
-- Generic audit trigger for sensitive tables. Records who changed what; for
-- updates, which columns changed (names only, never values).
-- ---------------------------------------------------------------------------
create or replace function private.audit_row_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row     jsonb := to_jsonb(coalesce(new, old));
  v_changed text[];
begin
  if tg_op = 'UPDATE' then
    select array_agg(n.key order by n.key) into v_changed
    from jsonb_each(to_jsonb(new)) n
    join jsonb_each(to_jsonb(old)) o using (key)
    where n.value is distinct from o.value and n.key <> 'updated_at';
  end if;

  insert into public.audit_events (workspace_id, actor_user_id, action, target_type, target_id, metadata)
  values (
    (v_row ->> 'workspace_id')::uuid,
    auth.uid(),
    lower(tg_op),
    tg_table_name,
    (v_row ->> 'id')::uuid,
    jsonb_strip_nulls(jsonb_build_object(
      'changed', v_changed,
      'status', v_row ->> 'status')));
  return coalesce(new, old);
end;
$$;

create trigger workspace_members_audit after insert or update on public.workspace_members
  for each row execute function private.audit_row_change();
create trigger department_members_audit after insert or update on public.department_members
  for each row execute function private.audit_row_change();

-- ---------------------------------------------------------------------------
-- switch_workspace: the only way to change the active workspace.
-- Verifies membership, records the switch, writes an audit event.
-- ---------------------------------------------------------------------------
create or replace function public.switch_workspace(p_workspace_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_session uuid := private.jwt_session_id();
  v_uid     uuid := auth.uid();
begin
  if v_uid is null or v_session is null then
    raise exception 'not authenticated' using errcode = 'insufficient_privilege';
  end if;
  if not exists (
    select 1 from public.workspace_members m
    join public.workspaces w on w.id = m.workspace_id and w.deleted_at is null
    where m.workspace_id = p_workspace_id and m.user_id = v_uid and m.deleted_at is null) then
    raise exception 'not a member of this workspace' using errcode = 'insufficient_privilege';
  end if;

  insert into public.session_contexts (session_id, user_id, active_workspace_id, updated_at)
  values (v_session, v_uid, p_workspace_id, now())
  on conflict (session_id) do update
    set active_workspace_id = excluded.active_workspace_id, updated_at = now()
    where public.session_contexts.user_id = v_uid;

  insert into public.audit_events (workspace_id, actor_user_id, action, target_type, target_id)
  values (p_workspace_id, v_uid, 'switch_workspace', 'workspace', p_workspace_id);

  return p_workspace_id;
end;
$$;

revoke all on function public.switch_workspace(uuid) from public, anon;
grant execute on function public.switch_workspace(uuid) to authenticated;

-- Current workspace for the app shell (id, kind, name, my role).
create or replace function public.current_workspace()
returns table (id uuid, kind public.workspace_kind, name text, role public.member_role)
language sql
stable
security definer
set search_path = ''
as $$
  select w.id, w.kind, w.name, private.role_in(w.id)
  from public.workspaces w
  where w.id = private.active_ws();
$$;
revoke all on function public.current_workspace() from public, anon;
grant execute on function public.current_workspace() to authenticated;
