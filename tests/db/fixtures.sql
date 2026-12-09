-- Test fixtures. Loaded inside each test's transaction (rolled back afterwards).
-- Cast:
--   owner    founder of NAMETBC HQ, owner of JA WAR ROOM HQ
--   lead_s   lead of Social & Content
--   lead_p   lead of Paid Media & Growth
--   member   member of Social & Content, staffed on project P1 only
--   outsider agency member on no projects
-- Data:
--   C1 (Social) -> P1 (member on it), P3 ; C2 (Paid) -> P2
--   T1 on P1, T2 on P2, T3 on P3 ; invoices I1 (C1), I2 (C2)
--   R1 report C1/P1 draft ; R2 report C2 client-level draft

create schema tests;
grant usage on schema tests to authenticated;

create table tests.ids (label text primary key, id uuid not null);
grant select on tests.ids to authenticated;

create function tests.id(p_label text) returns uuid language sql stable security definer set search_path = '' as $$
  select id from tests.ids where label = p_label;
$$;

-- JWT claims for a cast member: {"sub": <user>, "session_id": <session>, "role": "authenticated"}
create function tests.claims(p_label text) returns text language sql stable security definer set search_path = '' as $$
  select json_build_object('sub', tests.id(p_label), 'session_id', tests.id('session_' || p_label),
                           'role', 'authenticated')::text;
$$;
grant execute on all functions in schema tests to authenticated;

-- Users and sessions
insert into tests.ids values
  ('owner',    '00000000-0000-0000-0000-0000000000a1'),
  ('lead_s',   '00000000-0000-0000-0000-0000000000a2'),
  ('lead_p',   '00000000-0000-0000-0000-0000000000a3'),
  ('member',   '00000000-0000-0000-0000-0000000000a4'),
  ('outsider', '00000000-0000-0000-0000-0000000000a5'),
  ('session_owner',    '00000000-0000-0000-0000-0000000005a1'),
  ('session_lead_s',   '00000000-0000-0000-0000-0000000005a2'),
  ('session_lead_p',   '00000000-0000-0000-0000-0000000005a3'),
  ('session_member',   '00000000-0000-0000-0000-0000000005a4'),
  ('session_outsider', '00000000-0000-0000-0000-0000000005a5');

insert into auth.users (id, email)
select id, label || '@example.test' from tests.ids where label not like 'session_%';

-- Workspaces via the real bootstrap
do $$
declare r jsonb;
begin
  r := private.bootstrap_owner(tests.id('owner'));
  insert into tests.ids values
    ('personal', (r ->> 'personal_workspace_id')::uuid),
    ('agency',   (r ->> 'agency_workspace_id')::uuid);
  insert into tests.ids select 'dept_social', id from public.departments where name = 'Social & Content'
    and workspace_id = (r ->> 'agency_workspace_id')::uuid;
  insert into tests.ids select 'dept_paid',   id from public.departments where name = 'Paid Media & Growth'
    and workspace_id = (r ->> 'agency_workspace_id')::uuid;
  insert into tests.ids select 'svc_social',  id from public.services where key = 'social_media_management'
    and workspace_id = (r ->> 'agency_workspace_id')::uuid;
end $$;

insert into public.workspace_members (workspace_id, user_id, role) values
  (tests.id('agency'), tests.id('lead_s'),   'lead'),
  (tests.id('agency'), tests.id('lead_p'),   'lead'),
  (tests.id('agency'), tests.id('member'),   'member'),
  (tests.id('agency'), tests.id('outsider'), 'member');

insert into public.department_members (workspace_id, department_id, user_id, is_lead) values
  (tests.id('agency'), tests.id('dept_social'), tests.id('lead_s'), true),
  (tests.id('agency'), tests.id('dept_paid'),   tests.id('lead_p'), true),
  (tests.id('agency'), tests.id('dept_social'), tests.id('member'), false);

-- Clients, projects, tasks
insert into tests.ids values
  ('C1', '00000000-0000-0000-0000-00000000c001'), ('C2', '00000000-0000-0000-0000-00000000c002'),
  ('P1', '00000000-0000-0000-0000-00000000b001'), ('P2', '00000000-0000-0000-0000-00000000b002'),
  ('P3', '00000000-0000-0000-0000-00000000b003'),
  ('T1', '00000000-0000-0000-0000-00000000d001'), ('T2', '00000000-0000-0000-0000-00000000d002'),
  ('T3', '00000000-0000-0000-0000-00000000d003'),
  ('I1', '00000000-0000-0000-0000-00000000e001'), ('I2', '00000000-0000-0000-0000-00000000e002'),
  ('R1', '00000000-0000-0000-0000-00000000f001'), ('R2', '00000000-0000-0000-0000-00000000f002'),
  ('N1', '00000000-0000-0000-0000-000000001001');

insert into public.clients (id, workspace_id, department_id, name) values
  (tests.id('C1'), tests.id('agency'), tests.id('dept_social'), 'Client One'),
  (tests.id('C2'), tests.id('agency'), tests.id('dept_paid'),   'Client Two');

insert into public.projects (id, workspace_id, client_id, name) values
  (tests.id('P1'), tests.id('agency'), tests.id('C1'), 'C1 launch'),
  (tests.id('P2'), tests.id('agency'), tests.id('C2'), 'C2 ads'),
  (tests.id('P3'), tests.id('agency'), tests.id('C1'), 'C1 PR');

insert into public.project_members (workspace_id, client_id, project_id, user_id) values
  (tests.id('agency'), tests.id('C1'), tests.id('P1'), tests.id('member'));

insert into public.tasks (id, workspace_id, client_id, project_id, title, priority, due_at) values
  (tests.id('T1'), tests.id('agency'), tests.id('C1'), tests.id('P1'), 'Shoot reel', 'high', now() + interval '2 days'),
  (tests.id('T2'), tests.id('agency'), tests.id('C2'), tests.id('P2'), 'Ad set review', 'normal', null),
  (tests.id('T3'), tests.id('agency'), tests.id('C1'), tests.id('P3'), 'Press list', 'low', null);

insert into public.task_assignees (workspace_id, task_id, user_id) values
  (tests.id('agency'), tests.id('T1'), tests.id('owner'));

-- Finance and CRM
insert into public.invoices (id, workspace_id, client_id, number, amount, status, due_date) values
  (tests.id('I1'), tests.id('agency'), tests.id('C1'), 'INV-001', 1000, 'sent', current_date + 14),
  (tests.id('I2'), tests.id('agency'), tests.id('C2'), 'INV-002', 2500, 'paid', current_date - 3);
insert into public.finance_entries (workspace_id, client_id, kind, category, amount, date) values
  (tests.id('agency'), tests.id('C1'), 'revenue', 'retainer', 1000, date '2026-11-15'),
  (tests.id('agency'), tests.id('C2'), 'revenue', 'retainer', 2500, date '2026-11-20'),
  (tests.id('agency'), null,           'cost',    'software',  300, date '2026-11-01');
insert into public.crm_contacts (workspace_id, name) values (tests.id('agency'), 'Prospect Person');

-- Reports
insert into public.reports (id, workspace_id, client_id, project_id, period, status) values
  (tests.id('R1'), tests.id('agency'), tests.id('C1'), tests.id('P1'), '2026-11', 'draft'),
  (tests.id('R2'), tests.id('agency'), tests.id('C2'), null,           '2026-11', 'draft');

-- Personal data
insert into public.notes (id, workspace_id, title, body) values
  (tests.id('N1'), tests.id('personal'), 'Private note', 'owner only');

-- Agents: production may read content without approval; nothing else allowlisted.
update public.ai_agents set status = 'active';
insert into public.ai_agent_tools (workspace_id, agent_id, tool_key, requires_approval)
select workspace_id, id, 'content.read', false from public.ai_agents where key = 'production';
insert into public.ai_agent_tools (workspace_id, agent_id, tool_key, requires_approval)
select workspace_id, id, 'content.update_stage', true from public.ai_agents where key = 'production';
insert into public.ai_agent_tools (workspace_id, agent_id, tool_key, requires_approval)
select workspace_id, id, 'finance.read', false from public.ai_agents where key = 'finance';
insert into public.ai_agent_tools (workspace_id, agent_id, tool_key, requires_approval)
select workspace_id, id, 'notes.read', false from public.ai_agents where key = 'chief_of_staff';

-- Knowledge: K1 personal, K2 business all_internal, K3 business founders-only,
-- K4 client C2 knowledge, K5 Social-department-only
insert into tests.ids values
  ('K1', '00000000-0000-0000-0000-00000000aa01'), ('K2', '00000000-0000-0000-0000-00000000aa02'),
  ('K3', '00000000-0000-0000-0000-00000000aa03'), ('K4', '00000000-0000-0000-0000-00000000aa04'),
  ('K5', '00000000-0000-0000-0000-00000000aa05');
insert into public.knowledge_items (id, workspace_id, client_id, title, body, visibility, department_id) values
  (tests.id('K1'), tests.id('personal'), null, 'Personal pricing idea', 'secret pineapple', 'all_internal', null),
  (tests.id('K2'), tests.id('agency'),   null, 'Agency onboarding SOP', 'pineapple onboarding steps', 'all_internal', null),
  (tests.id('K3'), tests.id('agency'),   null, 'Founder pricing strategy', 'pineapple margins', 'founders', null),
  (tests.id('K4'), tests.id('agency'),   tests.id('C2'), 'Client Two brand voice', 'pineapple tone', 'all_internal', null),
  (tests.id('K5'), tests.id('agency'),   null, 'Social team playbook', 'pineapple hooks', 'department', tests.id('dept_social'));
insert into public.knowledge_chunks (workspace_id, item_id, chunk_no, content)
select workspace_id, id, 1, body from public.knowledge_items;

insert into public.capture_addresses (workspace_id, user_id, address_token) values
  (tests.id('personal'), tests.id('owner'), 'personal-token'),
  (tests.id('agency'),   tests.id('owner'), 'business-token');

-- Every cast member starts in a known context.
insert into public.session_contexts (session_id, user_id, active_workspace_id)
select tests.id('session_' || l), tests.id(l), tests.id('agency')
from unnest(array['owner','lead_s','lead_p','member','outsider']) l;
