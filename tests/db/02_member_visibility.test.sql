-- §9 test 1: members see whole projects they're on, nothing else, even by guessing ids.
select plan(13);

set local role authenticated;
select set_config('request.jwt.claims', tests.claims('member'), true);

select results_eq('select id from public.projects order by id', format('values (%L::uuid)', tests.id('P1')),
                  'member sees only project P1');
select results_eq('select id from public.tasks order by id', format('values (%L::uuid)', tests.id('T1')),
                  'member sees only tasks on P1');
select results_eq('select id from public.clients', format('values (%L::uuid)', tests.id('C1')),
                  'member sees only the client of their project');
select is((select count(*) from public.tasks where id = tests.id('T3')), 0::bigint,
          'member cannot read T3 by guessing its id');
select is((select count(*) from public.projects where id = tests.id('P2')), 0::bigint,
          'member cannot read P2 by guessing its id');
select is((select count(*) from public.reports), 1::bigint, 'member reads the report attached to their project');

-- Writes
select throws_ok(format($$insert into public.tasks (workspace_id, client_id, project_id, title)
                         values (%L, %L, %L, 'New task on my project')$$,
                        tests.id('agency'), tests.id('C1'), tests.id('P1')),
                 '42501', null, 'member cannot create tasks, even on their own project (owner rule, Phase 3)');
select throws_ok(format($$insert into public.tasks (workspace_id, client_id, project_id, title)
                         values (%L, %L, %L, 'Sneaky')$$,
                        tests.id('agency'), tests.id('C1'), tests.id('P3')),
                 '42501', null, 'member cannot add a task to a project they are not on');

update public.tasks set title = 'hacked' where id = tests.id('T3');
update public.reports set status = 'released' where id = tests.id('R1');
reset role;
select is((select title from public.tasks where id = tests.id('T3')), 'Press list', 'member update to T3 had no effect');
select is((select status::text from public.reports where id = tests.id('R1')), 'draft', 'member cannot change a report (read-only)');

-- An agency member on no projects sees nothing client-related.
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('outsider'), true);
select is((select count(*) from public.clients) + (select count(*) from public.projects) + (select count(*) from public.tasks),
          0::bigint, 'unstaffed member sees no clients, projects or tasks');
select is((select count(*) from public.services), 10::bigint, 'unstaffed member still reads the services list');
select is((select count(*) from public.internal_comments), 0::bigint, 'unstaffed member sees no internal comments');
reset role;

select * from finish();
