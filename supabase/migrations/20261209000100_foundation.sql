-- =============================================================================
-- 0100 Foundation: extensions, enums, shared trigger functions
-- Design: NAMETBC_OS_HANDOVER/CORE_DOCUMENTS/07_DATABASE_AND_DATA_MODEL.md (v1.1)
-- =============================================================================

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists vector with schema extensions;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.workspace_kind as enum ('personal', 'agency');
create type public.member_role    as enum ('owner', 'founder', 'lead', 'member');
create type public.user_kind      as enum ('internal', 'client_contact');
create type public.storage_provider as enum ('dropbox', 'google_drive');
create type public.file_provider  as enum ('dropbox', 'google_drive', 'internal');
create type public.approval_decision as enum ('approved', 'amendments_requested');
create type public.report_status  as enum ('draft', 'in_review', 'approved', 'released');
create type public.generated_by   as enum ('user', 'ai');
create type public.invoice_status as enum ('draft', 'sent', 'paid', 'overdue', 'void');
create type public.finance_kind   as enum ('revenue', 'cost');
create type public.document_kind  as enum ('contract', 'brand_asset', 'other');
create type public.integration_status as enum ('not_connected', 'connected', 'error', 'revoked');
create type public.approval_request_status as enum ('pending', 'approved', 'rejected', 'executed', 'failed');
create type public.requester_kind as enum ('user', 'agent');
create type public.share_kind     as enum ('my_tasks', 'my_meetings', 'headline_totals');

-- ---------------------------------------------------------------------------
-- updated_at maintenance
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Rejects UPDATE and DELETE on append-only tables (audit_events, knowledge_versions).
-- Purge jobs set app.purge_mode = 'on' inside a SECURITY DEFINER function; even
-- then only rows older than the retention window (TG_ARGV[0], a column name and
-- TG_ARGV[1], an interval) may be deleted. Users have no DELETE grant regardless.
-- ---------------------------------------------------------------------------
create or replace function public.forbid_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_ts timestamptz;
begin
  if tg_op = 'DELETE'
     and coalesce(current_setting('app.purge_mode', true), '') = 'on'
     and tg_nargs = 2 then
    execute format('select ($1).%I', tg_argv[0]) into v_ts using old;
    if v_ts < now() - tg_argv[1]::interval then
      return old;
    end if;
  end if;
  raise exception '% is append-only: % is not allowed', tg_table_name, tg_op
    using errcode = 'insufficient_privilege';
end;
$$;
