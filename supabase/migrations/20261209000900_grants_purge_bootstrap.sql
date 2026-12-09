-- =============================================================================
-- 0900 Grants, profile creation, purge jobs, storage, owner bootstrap
-- 07_DATABASE_AND_DATA_MODEL.md §1, §8
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Grants. Nothing for anon. Authenticated users never hard-delete or truncate
-- (deletes are soft: set deleted_at). Append-only and system tables are
-- read-only for users.
-- ---------------------------------------------------------------------------
revoke all on all tables    in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke all on all functions in schema public from anon;
revoke all on all functions in schema private from anon, public;
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on functions from anon;

grant select, insert, update on all tables in schema public to authenticated;
revoke delete, truncate on all tables in schema public from authenticated;
grant execute on all functions in schema private to authenticated;

revoke insert, update on public.session_contexts   from authenticated;
revoke update         on public.audit_events       from authenticated;
revoke insert, update on public.knowledge_versions from authenticated;
revoke insert, update on public.shared_items       from authenticated;
revoke insert, update on public.review_digests     from authenticated;
revoke update         on public.approval_requests  from authenticated;  -- decided via decide_approval()
revoke update         on public.knowledge_suggestions from authenticated;  -- decided via decide_suggestion()
revoke insert, update on public.metric_snapshots   from authenticated;  -- written by sync jobs
revoke insert, update on public.client_feedback    from authenticated;  -- portal phase
grant select on public.invoice_status_v to authenticated;

-- ---------------------------------------------------------------------------
-- Profile row for every new login.
-- ---------------------------------------------------------------------------
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1), ''))
  on conflict (user_id) do nothing;
  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- ---------------------------------------------------------------------------
-- Purge: soft-deleted rows after 30 days, audit rows after 12 months.
-- Child rows are purged before parents; a parent still referenced is retried
-- on the next run.
-- ---------------------------------------------------------------------------
create or replace function private.purge_expired()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t      record;
  n      int;
  result jsonb := '{}'::jsonb;
begin
  for t in
    select c.table_name
    from information_schema.columns c
    join information_schema.tables tb
      on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
    where c.table_schema = 'public' and c.column_name = 'deleted_at'
    order by (select count(*) from information_schema.table_constraints tc
              where tc.table_schema = 'public' and tc.table_name = c.table_name
                and tc.constraint_type = 'FOREIGN KEY') desc
  loop
    begin
      execute format('delete from public.%I where deleted_at < now() - interval ''30 days''', t.table_name);
      get diagnostics n = row_count;
      if n > 0 then result := result || jsonb_build_object(t.table_name, n); end if;
    exception when foreign_key_violation then
      result := result || jsonb_build_object(t.table_name, 'deferred');
    end;
  end loop;

  perform set_config('app.purge_mode', 'on', true);
  delete from public.audit_events where occurred_at < now() - interval '12 months';
  get diagnostics n = row_count;
  perform set_config('app.purge_mode', 'off', true);
  return result || jsonb_build_object('audit_events', n);
end;
$$;
revoke all on function private.purge_expired() from public, anon, authenticated;

-- Daily at 03:00 UTC, where pg_cron is available (Supabase). Skipped locally.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    execute $c$select cron.schedule('purge-expired', '0 3 * * *', 'select private.purge_expired()')$c$;
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Private storage bucket for contracts and brand assets (Supabase only).
-- Objects are reachable only if the matching documents row is visible to you.
-- ---------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public) values ('documents', 'documents', false)
      on conflict (id) do nothing;
    execute $p$create policy documents_bucket_select on storage.objects for select to authenticated using (
      bucket_id = 'documents' and exists (select 1 from public.documents d where d.storage_path = name))$p$;
    execute $p$create policy documents_bucket_insert on storage.objects for insert to authenticated with check (
      bucket_id = 'documents' and exists (select 1 from public.documents d where d.storage_path = name))$p$;
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Owner bootstrap. Run once, by the owner, from the SQL editor (service role):
--   select private.bootstrap_owner('<owner auth user id>');
-- Creates JA WAR ROOM HQ and NAMETBC HQ, memberships, departments, services,
-- content stages and the confirmed agent line-up (status 'proposed' until each
-- agent's tool allowlist is reviewed with its module).
-- ---------------------------------------------------------------------------
create or replace function private.bootstrap_owner(
  p_owner uuid,
  p_personal_name text default 'JA WAR ROOM HQ',
  p_agency_name   text default 'NAMETBC HQ')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_personal uuid;
  v_agency   uuid;
begin
  if exists (select 1 from public.workspaces where owner_user_id = p_owner) then
    raise exception 'owner already bootstrapped';
  end if;

  insert into public.profiles (user_id) values (p_owner) on conflict do nothing;

  insert into public.workspaces (kind, name, owner_user_id) values ('personal', p_personal_name, p_owner)
    returning id into v_personal;
  insert into public.workspaces (kind, name, owner_user_id) values ('agency', p_agency_name, p_owner)
    returning id into v_agency;

  insert into public.workspace_members (workspace_id, user_id, role) values
    (v_personal, p_owner, 'owner'),
    (v_agency,   p_owner, 'founder');

  insert into public.departments (workspace_id, name) values
    (v_agency, 'Social & Content'),
    (v_agency, 'Paid Media & Growth'),
    (v_agency, 'Brand, PR & Talent');

  insert into public.services (workspace_id, key, name) values
    (v_agency, 'social_media_management', 'Social media management'),
    (v_agency, 'content_creation_and_production', 'Content creation & production'),
    (v_agency, 'creative_direction', 'Creative direction'),
    (v_agency, 'paid_advertising_performance_marketing', 'Paid advertising & performance marketing'),
    (v_agency, 'influencer_and_talent_management', 'Influencer & talent management'),
    (v_agency, 'brand_strategy', 'Brand strategy'),
    (v_agency, 'digital_marketing', 'Digital marketing'),
    (v_agency, 'website_management_as_a_service', 'Website management'),
    (v_agency, 'crm_and_email_marketing', 'CRM & email marketing'),
    (v_agency, 'pr_communications', 'PR & communications');

  insert into public.content_stages (workspace_id, key, label, position)
  select v_agency, s.key, s.label, s.pos
  from (values
    ('brief', 'Brief', 1), ('internal_review', 'Internal review', 2), ('client_review', 'Client review', 3),
    ('amendments', 'Amendments', 4), ('approved', 'Approved', 5), ('date_confirmed', 'Date confirmed', 6),
    ('shot', 'Shot', 7), ('post_production', 'Post production', 8), ('edit_internal_review', 'Edit internal review', 9),
    ('edit_client_review', 'Edit client review', 10), ('edit_amendments', 'Edit amendments', 11),
    ('final_approved', 'Final approved', 12), ('scheduled', 'Scheduled', 13), ('published', 'Published', 14)
  ) as s(key, label, pos);

  insert into public.ai_agents (workspace_id, key, name, purpose, founders_only) values
    (v_personal, 'chief_of_staff', 'Chief of Staff', 'Personal assistant: briefings, Personal Brain, personal planning', false),
    (v_agency, 'business_orchestrator', 'Business Assistant', 'Routes requests to the specialist agents', false),
    (v_agency, 'operations', 'Operations', 'Workload, overdue work, in-app nudges', false),
    (v_agency, 'project_management', 'Project Management', 'Tasks and deadlines, only when instructed', false),
    (v_agency, 'production', 'Production', 'Content pipeline from brief to published; caption drafts', false),
    (v_agency, 'client_services', 'Client Services', 'Client status, client knowledge, message drafts, report assembly', false),
    (v_agency, 'growth_marketing', 'Growth & Marketing', 'Analytics and performance insights', false),
    (v_agency, 'finance', 'Finance', 'Invoices, margins, profitability', true);

  insert into public.share_rules (workspace_id, agency_workspace_id, kind, enabled, created_by) values
    (v_personal, v_agency, 'my_tasks', false, p_owner),
    (v_personal, v_agency, 'my_meetings', false, p_owner),
    (v_personal, v_agency, 'headline_totals', false, p_owner);

  return jsonb_build_object('personal_workspace_id', v_personal, 'agency_workspace_id', v_agency);
end;
$$;
revoke all on function private.bootstrap_owner(uuid, text, text) from public, anon, authenticated;
