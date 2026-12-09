-- =============================================================================
-- 1001 Phase 3: assignment guards
-- * People can be removed from a task or project (soft delete) and added back
--   later: uniqueness now applies to live rows only.
-- * Only active members of the workspace can be assigned or staffed.
-- =============================================================================

alter table public.task_assignees  drop constraint task_assignees_task_id_user_id_key;
alter table public.project_members drop constraint project_members_project_id_user_id_key;
create unique index task_assignees_live_unique  on public.task_assignees (task_id, user_id)     where deleted_at is null;
create unique index project_members_live_unique on public.project_members (project_id, user_id) where deleted_at is null;

create or replace function private.is_active_member(p_ws uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.workspace_members m
    where m.workspace_id = p_ws and m.user_id = p_user and m.deleted_at is null);
$$;

drop policy task_assignees_insert on public.task_assignees;
create policy task_assignees_insert on public.task_assignees for insert to authenticated with check (
  private.in_ctx(workspace_id)
  and private.is_active_member(workspace_id, user_id)
  and exists (select 1 from public.tasks t where t.id = task_id and private.can_lead_client(t.client_id)));

drop policy project_members_insert on public.project_members;
create policy project_members_insert on public.project_members for insert to authenticated with check (
  private.in_ctx(workspace_id)
  and private.is_active_member(workspace_id, user_id)
  and private.can_lead_client(client_id));
