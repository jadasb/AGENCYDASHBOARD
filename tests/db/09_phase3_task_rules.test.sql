-- Phase 3 owner rules: founders do everything; department leads create projects and
-- assign tasks for their department's clients; members update their own tasks only
-- (status and blocked), never deadlines or assignees. Statuses are fixed lists.
select plan(23);

-- Fixture extras: give the member T1 (on P1, Social client); a user outside the agency.
insert into tests.ids values ('stranger', '00000000-0000-0000-0000-0000000000a9');
insert into auth.users (id, email) values (tests.id('stranger'), 'stranger@example.test');
insert into public.task_assignees (workspace_id, task_id, user_id) values
  (tests.id('agency'), tests.id('T1'), tests.id('member'));

-- ---- Member ---------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('member'), true);

select lives_ok(format($$update public.tasks set status = 'in_progress', blocked = true where id = %L$$, tests.id('T1')),
                'member can change status and blocked on their own task');
select throws_ok(format($$update public.tasks set due_at = now() + interval '9 days' where id = %L$$, tests.id('T1')),
                 '42501', null, 'member cannot move the deadline of their own task');
select throws_ok(format($$update public.tasks set title = 'renamed' where id = %L$$, tests.id('T1')),
                 '42501', null, 'member cannot rename their own task');
select throws_ok(format($$update public.tasks set deleted_at = now() where id = %L$$, tests.id('T1')),
                 '42501', null, 'member cannot delete their own task');
select throws_ok(format($$insert into public.task_assignees (workspace_id, task_id, user_id) values (%L, %L, %L)$$,
                        tests.id('agency'), tests.id('T1'), tests.id('outsider')),
                 '42501', null, 'member cannot assign people');
select throws_ok(format($$insert into public.projects (workspace_id, client_id, name) values (%L, %L, 'Mine')$$,
                        tests.id('agency'), tests.id('C1')),
                 '42501', null, 'member cannot create projects');
select throws_ok(format($$update public.tasks set status = 'finished' where id = %L$$, tests.id('T1')),
                 '23514', null, 'task status must be one of the agreed statuses');

-- Done stamps completed_at; reopening clears it.
update public.tasks set status = 'done' where id = tests.id('T1');
reset role;
select isnt((select completed_at from public.tasks where id = tests.id('T1')), null, 'done stamps completed_at');
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('member'), true);
update public.tasks set status = 'review' where id = tests.id('T1');
reset role;
select is((select completed_at from public.tasks where id = tests.id('T1')), null, 'reopening clears completed_at');

-- ---- Social lead ----------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('lead_s'), true);

select lives_ok(format($$insert into public.projects (workspace_id, client_id, name, status) values (%L, %L, 'Lead project', 'briefing')$$,
                       tests.id('agency'), tests.id('C1')),
                'Social lead can create a project for their client');
select throws_ok(format($$insert into public.projects (workspace_id, client_id, name) values (%L, %L, 'Other dept')$$,
                        tests.id('agency'), tests.id('C2')),
                 '42501', null, 'Social lead cannot create a project for the Paid client');
select lives_ok(format($$insert into public.tasks (workspace_id, client_id, project_id, title, priority, due_at)
                        values (%L, %L, %L, 'Lead task', 'urgent', now() + interval '1 day')$$,
                       tests.id('agency'), tests.id('C1'), tests.id('P3')),
                'Social lead can create a task with a deadline for their client');
select lives_ok(format($$update public.tasks set due_at = now() + interval '5 days' where id = %L$$, tests.id('T1')),
                'Social lead can move a deadline on their client''s task');
select lives_ok(format($$insert into public.task_assignees (workspace_id, task_id, user_id) values (%L, %L, %L)$$,
                       tests.id('agency'), tests.id('T3'), tests.id('member')),
                'Social lead can assign a task for their client');
select throws_ok(format($$insert into public.task_assignees (workspace_id, task_id, user_id) values (%L, %L, %L)$$,
                        tests.id('agency'), tests.id('T3'), tests.id('stranger')),
                 '42501', null, 'cannot assign someone who is not a member of the agency');
select lives_ok(format($$update public.task_assignees set deleted_at = now() where task_id = %L and user_id = %L$$,
                       tests.id('T3'), tests.id('member')),
                'Social lead can remove an assignee');
select lives_ok(format($$insert into public.task_assignees (workspace_id, task_id, user_id) values (%L, %L, %L)$$,
                       tests.id('agency'), tests.id('T3'), tests.id('member')),
                'a removed assignee can be assigned again');
select throws_ok(format($$insert into public.clients (workspace_id, department_id, name) values (%L, %L, 'New co')$$,
                        tests.id('agency'), tests.id('dept_social')),
                 '42501', null, 'leads cannot create clients (founders only)');
select throws_ok(format($$update public.projects set status = 'archived' where id = %L$$, tests.id('P1')),
                 '23514', null, 'project status must be one of the agreed statuses');
select lives_ok(format($$insert into public.client_services (workspace_id, client_id, service_id) values (%L, %L, %L)$$,
                       tests.id('agency'), tests.id('C1'), tests.id('svc_social')),
                'Social lead can record services bought by their client');
reset role;
select ok(exists (select 1 from public.audit_events where target_type = 'task_assignees'
                  and actor_user_id = tests.id('lead_s')), 'assignment is audited');

-- ---- Founder ---------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('owner'), true);
select lives_ok(format($$insert into public.clients (workspace_id, department_id, name, status, engagement_type)
                        values (%L, %L, 'Founder client', 'pipeline', 'retainer')$$,
                       tests.id('agency'), tests.id('dept_paid')),
                'founder can create a client in Pipeline on a retainer');
select throws_ok(format($$insert into public.clients (workspace_id, department_id, name, status) values (%L, %L, 'Bad', 'prospect')$$,
                        tests.id('agency'), tests.id('dept_paid')),
                 '23514', null, 'client status must be one of the agreed statuses');
reset role;

select * from finish();
