-- =============================================================================
-- 0800 Second Brain knowledge layer (v1.1)
-- 07_DATABASE_AND_DATA_MODEL.md §11, 11_SECOND_BRAIN_AND_KNOWLEDGE.md
-- Domain comes from location: personal workspace = Personal Brain;
-- agency + no client = Business Brain; agency + client = Client Knowledge.
-- (Replaces the v1.0 placeholder `knowledge_articles`: an SOP is a knowledge_item.)
-- =============================================================================

create type public.knowledge_kind as enum
  ('note', 'idea', 'link', 'document', 'reference', 'decision', 'sop', 'brand_guideline', 'preference', 'learning');
create type public.epistemic_status as enum ('verified', 'user_decision', 'ai_suggestion', 'unverified');
create type public.knowledge_visibility as enum ('all_internal', 'department', 'founders');
create type public.knowledge_source as enum
  ('manual', 'email', 'web_clip', 'import_apple_notes', 'import_gdrive', 'import_dropbox', 'ai_approved');
create type public.knowledge_link_target as enum
  ('knowledge_item', 'profile', 'crm_contact', 'client', 'project', 'task', 'document', 'file_ref');
create type public.knowledge_relation as enum ('about', 'references', 'decided_in', 'supersedes', 'related');
create type public.suggestion_kind as enum
  ('new_item', 'summary', 'insight', 'tag', 'link', 'filing', 'update', 'conflict');
create type public.suggestion_status as enum ('pending', 'accepted', 'rejected');
create type public.index_provider as enum ('gdrive', 'dropbox', 'apple_notes_export');

create table public.knowledge_items (
  id               uuid primary key default gen_random_uuid(),
  workspace_id     uuid not null references public.workspaces (id),
  client_id        uuid,
  kind             public.knowledge_kind not null default 'note',
  title            text not null,
  body             text not null default '',
  epistemic_status public.epistemic_status not null default 'unverified',
  visibility       public.knowledge_visibility not null default 'all_internal',
  department_id    uuid,
  client_visible   boolean not null default false,
  in_inbox         boolean not null default true,
  source_type      public.knowledge_source not null default 'manual',
  source_ref       text,
  current_version  int not null default 1,
  created_by       uuid references auth.users (id) default auth.uid(),
  search_tsv       tsvector generated always as
                     (to_tsvector('simple', coalesce(title, '') || ' ' || coalesce(body, ''))) stored,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  deleted_at       timestamptz,
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id),
  foreign key (department_id, workspace_id) references public.departments (id, workspace_id),
  constraint knowledge_department_visibility check (visibility <> 'department' or department_id is not null),
  unique (id, workspace_id)
);
create index on public.knowledge_items using gin (search_tsv);
create index on public.knowledge_items (workspace_id, client_id) where deleted_at is null;

-- Append-only version history.
create table public.knowledge_versions (
  id               uuid primary key default gen_random_uuid(),
  workspace_id     uuid not null,
  item_id          uuid not null,
  version_no       int not null,
  title            text not null,
  body             text not null,
  epistemic_status public.epistemic_status not null,
  changed_by       uuid references auth.users (id),
  change_reason    text,
  created_at       timestamptz not null default now(),
  foreign key (item_id, workspace_id) references public.knowledge_items (id, workspace_id),
  unique (item_id, version_no)
);

create table public.decision_records (
  id                 uuid primary key default gen_random_uuid(),
  workspace_id       uuid not null,
  item_id            uuid not null,
  client_id          uuid,
  project_id         uuid,
  decided_at         timestamptz not null default now(),
  decided_by         uuid references auth.users (id) default auth.uid(),
  rationale          text,
  supersedes_item_id uuid,
  superseded         boolean not null default false,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  foreign key (item_id, workspace_id) references public.knowledge_items (id, workspace_id),
  foreign key (supersedes_item_id, workspace_id) references public.knowledge_items (id, workspace_id)
);

create table public.knowledge_links (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  from_item_id uuid not null,
  to_type      public.knowledge_link_target not null,
  to_id        uuid not null,
  relation     public.knowledge_relation not null default 'related',
  confirmed    boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (from_item_id, workspace_id) references public.knowledge_items (id, workspace_id),
  unique (from_item_id, to_type, to_id, relation)
);

create table public.knowledge_tags (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  name         text not null,
  created_at   timestamptz not null default now(),
  unique (workspace_id, name),
  unique (id, workspace_id)
);

create table public.knowledge_item_tags (
  workspace_id uuid not null,
  item_id      uuid not null,
  tag_id       uuid not null,
  created_at   timestamptz not null default now(),
  primary key (item_id, tag_id),
  foreign key (item_id, workspace_id) references public.knowledge_items (id, workspace_id),
  foreign key (tag_id, workspace_id) references public.knowledge_tags (id, workspace_id)
);

-- Embedding dimension is left open until the embeddings provider is chosen
-- (open decision). Add a typed column + HNSW index in a later migration.
create table public.knowledge_chunks (
  id              uuid primary key default gen_random_uuid(),
  workspace_id    uuid not null,
  item_id         uuid not null,
  chunk_no        int not null,
  content         text not null,
  embedding       extensions.vector,
  embedding_model text,
  source_hash     text,
  created_at      timestamptz not null default now(),
  foreign key (item_id, workspace_id) references public.knowledge_items (id, workspace_id) on delete cascade,
  unique (item_id, chunk_no)
);

create table public.knowledge_suggestions (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  client_id    uuid,
  kind         public.suggestion_kind not null,
  payload      jsonb not null default '{}'::jsonb,
  ai_run_id    uuid,
  status       public.suggestion_status not null default 'pending',
  decided_by   uuid references auth.users (id),
  decided_at   timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id)
);

-- One capture address per workspace per user, so a forwarded email can land in
-- exactly one domain. The token is random and unguessable.
create table public.capture_addresses (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null references public.workspaces (id),
  user_id       uuid not null references auth.users (id) default auth.uid(),
  address_token text not null unique default encode(extensions.gen_random_bytes(18), 'hex'),
  active        boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (workspace_id, user_id)
);

create table public.index_sources (
  id              uuid primary key default gen_random_uuid(),
  workspace_id    uuid not null references public.workspaces (id),
  client_id       uuid,
  provider        public.index_provider not null,
  root_ref        text not null,
  last_indexed_at timestamptz,
  status          text not null default 'idle',
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  foreign key (client_id, workspace_id) references public.clients (id, workspace_id)
);

create table public.review_digests (
  id           uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces (id),
  week_of      date not null,
  items        jsonb not null default '[]'::jsonb,
  created_at   timestamptz not null default now(),
  unique (workspace_id, week_of)
);

do $$
declare t text;
begin
  foreach t in array array['knowledge_items','decision_records','knowledge_links','knowledge_suggestions',
                           'capture_addresses','index_sources'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t || '_updated_at', t);
  end loop;
end $$;

create trigger knowledge_versions_append_only
  before update or delete on public.knowledge_versions
  for each row execute function public.forbid_mutation();

-- Client knowledge only exists in agency workspaces.
create or replace function private.knowledge_client_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (new.client_id is not null or new.visibility <> 'all_internal' or new.client_visible)
     and (select w.kind from public.workspaces w where w.id = new.workspace_id) <> 'agency' then
    raise exception 'client scope and visibility settings apply to agency knowledge only'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
create trigger knowledge_items_client_guard before insert or update on public.knowledge_items
  for each row execute function private.knowledge_client_guard();

-- Every insert/edit of title, body or status appends a version.
create or replace function private.knowledge_versioning()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.title is not distinct from old.title
       and new.body is not distinct from old.body
       and new.epistemic_status is not distinct from old.epistemic_status then
      return new;
    end if;
    new.current_version := old.current_version + 1;
  else
    new.current_version := 1;
  end if;
  insert into public.knowledge_versions (workspace_id, item_id, version_no, title, body, epistemic_status, changed_by, change_reason)
  values (new.workspace_id, new.id, new.current_version, new.title, new.body, new.epistemic_status, auth.uid(),
          nullif(current_setting('app.change_reason', true), ''));
  return new;
end;
$$;
-- AFTER INSERT so the FK target exists; BEFORE UPDATE so current_version is bumped.
create or replace function private.knowledge_versioning_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.knowledge_versions (workspace_id, item_id, version_no, title, body, epistemic_status, changed_by, change_reason)
  values (new.workspace_id, new.id, 1, new.title, new.body, new.epistemic_status, auth.uid(), 'created');
  return null;
end;
$$;
create trigger knowledge_items_version_insert after insert on public.knowledge_items
  for each row execute function private.knowledge_versioning_insert();
create trigger knowledge_items_version_update before update on public.knowledge_items
  for each row execute function private.knowledge_versioning();

-- Chunks inherit workspace from their item (checked by FK); links may not cross
-- workspaces or clients.
create or replace function private.knowledge_link_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_from_client uuid;
  v_to_ws       uuid;
  v_to_client   uuid;
  v_has_client  boolean := true;
begin
  select client_id into v_from_client from public.knowledge_items where id = new.from_item_id;

  case new.to_type
    when 'knowledge_item' then select workspace_id, client_id into v_to_ws, v_to_client from public.knowledge_items where id = new.to_id;
    when 'client'         then select workspace_id, id        into v_to_ws, v_to_client from public.clients where id = new.to_id;
    when 'project'        then select workspace_id, client_id into v_to_ws, v_to_client from public.projects where id = new.to_id;
    when 'task'           then select workspace_id, client_id into v_to_ws, v_to_client from public.tasks where id = new.to_id;
    when 'document'       then select workspace_id, client_id into v_to_ws, v_to_client from public.documents where id = new.to_id;
    when 'file_ref'       then select workspace_id, client_id into v_to_ws, v_to_client from public.file_refs where id = new.to_id;
    when 'crm_contact'    then select workspace_id, client_id into v_to_ws, v_to_client from public.crm_contacts where id = new.to_id;
    when 'profile' then
      select m.workspace_id into v_to_ws from public.workspace_members m
       where m.user_id = new.to_id and m.workspace_id = new.workspace_id and m.deleted_at is null;
      v_has_client := false;
  end case;

  if v_to_ws is null or v_to_ws <> new.workspace_id then
    raise exception 'knowledge links cannot cross workspaces' using errcode = 'check_violation';
  end if;
  if v_has_client and v_from_client is not null and v_to_client is not null and v_from_client <> v_to_client then
    raise exception 'knowledge links cannot cross clients' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
create trigger knowledge_links_guard before insert or update on public.knowledge_links
  for each row execute function private.knowledge_link_guard();

-- ---------------------------------------------------------------------------
-- Visibility rule for one item (used by items and, via join, everything else)
-- ---------------------------------------------------------------------------
create or replace function private.can_see_knowledge(p_ws uuid, p_client uuid, p_vis public.knowledge_visibility, p_dept uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.in_ctx(p_ws) and (
    private.is_personal_owner(p_ws)
    or (private.role_in(p_ws) in ('founder', 'lead', 'member')
        and (p_client is null or private.can_see_client(p_client))
        and case p_vis
              when 'all_internal' then true
              when 'founders'     then private.is_founder(p_ws)
              when 'department'   then private.is_founder(p_ws) or exists (
                 select 1 from public.department_members dm
                 where dm.department_id = p_dept and dm.user_id = auth.uid() and dm.deleted_at is null)
            end));
$$;

create or replace function private.can_see_knowledge_item(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.knowledge_items k
                 where k.id = p_item and k.deleted_at is null
                   and private.can_see_knowledge(k.workspace_id, k.client_id, k.visibility, k.department_id));
$$;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.knowledge_items       enable row level security;
alter table public.knowledge_versions    enable row level security;
alter table public.decision_records      enable row level security;
alter table public.knowledge_links       enable row level security;
alter table public.knowledge_tags        enable row level security;
alter table public.knowledge_item_tags   enable row level security;
alter table public.knowledge_chunks      enable row level security;
alter table public.knowledge_suggestions enable row level security;
alter table public.capture_addresses     enable row level security;
alter table public.index_sources         enable row level security;
alter table public.review_digests        enable row level security;

create policy knowledge_items_select on public.knowledge_items for select to authenticated using (
  private.live(deleted_at) and private.can_see_knowledge(workspace_id, client_id, visibility, department_id));
-- Direct writes can never claim to be approved AI output (only accept_suggestion can).
create policy knowledge_items_insert on public.knowledge_items for insert to authenticated with check (
  source_type <> 'ai_approved' and epistemic_status <> 'ai_suggestion'
  and private.can_see_knowledge(workspace_id, client_id, visibility, department_id));
create policy knowledge_items_update on public.knowledge_items for update to authenticated
  using (deleted_at is null and private.can_see_knowledge(workspace_id, client_id, visibility, department_id))
  with check (private.can_see_knowledge(workspace_id, client_id, visibility, department_id));

create policy knowledge_versions_select on public.knowledge_versions for select to authenticated using (
  private.can_see_knowledge_item(item_id));

create policy decision_records_select on public.decision_records for select to authenticated using (
  private.can_see_knowledge_item(item_id));
create policy decision_records_insert on public.decision_records for insert to authenticated with check (
  private.can_see_knowledge_item(item_id));
create policy decision_records_update on public.decision_records for update to authenticated
  using (private.can_see_knowledge_item(item_id)) with check (private.can_see_knowledge_item(item_id));

create policy knowledge_links_select on public.knowledge_links for select to authenticated using (
  private.can_see_knowledge_item(from_item_id));
create policy knowledge_links_insert on public.knowledge_links for insert to authenticated with check (
  private.can_see_knowledge_item(from_item_id));
create policy knowledge_links_update on public.knowledge_links for update to authenticated
  using (private.can_see_knowledge_item(from_item_id)) with check (private.can_see_knowledge_item(from_item_id));

create policy knowledge_tags_select on public.knowledge_tags for select to authenticated using (
  private.in_ctx(workspace_id));
create policy knowledge_tags_insert on public.knowledge_tags for insert to authenticated with check (
  private.in_ctx(workspace_id));

create policy knowledge_item_tags_select on public.knowledge_item_tags for select to authenticated using (
  private.can_see_knowledge_item(item_id));
create policy knowledge_item_tags_insert on public.knowledge_item_tags for insert to authenticated with check (
  private.can_see_knowledge_item(item_id));

-- Chunks mirror their parent item exactly.
create policy knowledge_chunks_select on public.knowledge_chunks for select to authenticated using (
  private.can_see_knowledge_item(item_id));
create policy knowledge_chunks_insert on public.knowledge_chunks for insert to authenticated with check (
  private.can_see_knowledge_item(item_id));

-- Suggestions: visible in context (scoped to client if set); decided via accept/reject functions.
create policy knowledge_suggestions_select on public.knowledge_suggestions for select to authenticated using (
  private.can_see_scoped(workspace_id, client_id));
create policy knowledge_suggestions_insert on public.knowledge_suggestions for insert to authenticated with check (
  status = 'pending' and decided_by is null and private.can_see_scoped(workspace_id, client_id));

create policy capture_addresses_select on public.capture_addresses for select to authenticated using (
  user_id = auth.uid() and private.in_ctx(workspace_id));
create policy capture_addresses_insert on public.capture_addresses for insert to authenticated with check (
  user_id = auth.uid() and private.in_ctx(workspace_id));
create policy capture_addresses_update on public.capture_addresses for update to authenticated
  using (user_id = auth.uid() and private.in_ctx(workspace_id))
  with check (user_id = auth.uid() and private.in_ctx(workspace_id));

create policy index_sources_all on public.index_sources for all to authenticated
  using (private.can_write_scoped(workspace_id, client_id))
  with check (private.can_write_scoped(workspace_id, client_id));

create policy review_digests_select on public.review_digests for select to authenticated using (
  private.in_ctx(workspace_id));

-- ---------------------------------------------------------------------------
-- Functions
-- ---------------------------------------------------------------------------

-- Accept a pending AI suggestion. Only a human, with permission for that scope.
create or replace function public.decide_suggestion(p_suggestion uuid, p_accept boolean)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.knowledge_suggestions;
  v_item uuid;
begin
  select * into s from public.knowledge_suggestions where id = p_suggestion for update;
  if not found or not private.can_see_scoped(s.workspace_id, s.client_id) then
    raise exception 'suggestion not found' using errcode = 'no_data_found';
  end if;
  if s.status <> 'pending' then
    raise exception 'suggestion already decided' using errcode = 'check_violation';
  end if;
  if not (private.is_personal_owner(s.workspace_id)
          or private.is_founder(s.workspace_id)
          or (s.client_id is not null and private.can_lead_client(s.client_id))
          or (s.client_id is null and private.role_in(s.workspace_id) = 'lead')) then
    raise exception 'not allowed to approve AI output here' using errcode = 'insufficient_privilege';
  end if;

  if p_accept and s.kind = 'new_item' then
    insert into public.knowledge_items (workspace_id, client_id, kind, title, body, epistemic_status, source_type, in_inbox)
    values (s.workspace_id, s.client_id,
            coalesce((s.payload ->> 'kind')::public.knowledge_kind, 'note'),
            coalesce(s.payload ->> 'title', 'Untitled'),
            coalesce(s.payload ->> 'body', ''),
            'ai_suggestion', 'ai_approved', false)
    returning id into v_item;
  end if;

  update public.knowledge_suggestions
     set status = case when p_accept then 'accepted'::public.suggestion_status else 'rejected'::public.suggestion_status end,
         decided_by = auth.uid(), decided_at = now()
   where id = p_suggestion;

  return v_item;
end;
$$;
revoke all on function public.decide_suggestion(uuid, boolean) from public, anon;
grant execute on function public.decide_suggestion(uuid, boolean) to authenticated;

-- Email capture. Called by the server's inbound-email webhook with the service
-- role. The token alone decides the workspace, so mail can only land in one domain.
create or replace function public.ingest_capture(p_token text, p_title text, p_body text, p_source_ref text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.capture_addresses;
  v_item uuid;
begin
  select * into a from public.capture_addresses where address_token = p_token and active;
  if not found then
    raise exception 'unknown capture address' using errcode = 'no_data_found';
  end if;
  insert into public.knowledge_items (workspace_id, kind, title, body, epistemic_status, source_type, source_ref, in_inbox, created_by)
  values (a.workspace_id, 'note', left(coalesce(nullif(p_title, ''), 'Captured email'), 300), coalesce(p_body, ''),
          'unverified', 'email', p_source_ref, true, a.user_id)
  returning id into v_item;
  return v_item;
end;
$$;
revoke all on function public.ingest_capture(text, text, text, text) from public, anon, authenticated;

-- Hybrid search (full text now; vector similarity joins once embeddings exist).
-- SECURITY INVOKER: RLS on knowledge_items applies, so results never cross domains.
create or replace function public.search_knowledge(p_query text, p_limit int default 20)
returns table (id uuid, title text, kind public.knowledge_kind, epistemic_status public.epistemic_status,
               client_id uuid, current_version int, updated_at timestamptz, rank real)
language sql
stable
security invoker
set search_path = ''
as $$
  select k.id, k.title, k.kind, k.epistemic_status, k.client_id, k.current_version, k.updated_at,
         ts_rank(k.search_tsv, websearch_to_tsquery('simple', p_query)) as rank
  from public.knowledge_items k
  where k.search_tsv @@ websearch_to_tsquery('simple', p_query)
  order by rank desc, k.updated_at desc
  limit least(greatest(p_limit, 1), 100);
$$;
revoke all on function public.search_knowledge(text, int) from public, anon;
grant execute on function public.search_knowledge(text, int) to authenticated;
