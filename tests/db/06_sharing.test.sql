-- §9 test 9: shared items contain only the allowed fields; sharing is one-way.
select plan(9);

select columns_are('public', 'shared_items',
  array['id', 'workspace_id', 'rule_id', 'kind', 'source_ref', 'title', 'due_at', 'starts_at',
        'priority', 'amount', 'period', 'synced_at'],
  'shared_items has only the allowed copy fields');

set local role authenticated;
select set_config('request.jwt.claims', tests.claims('owner'), true);

-- From agency context the refresh is refused.
select throws_ok('select public.refresh_shared_items()', '42501', null, 'refresh is refused outside personal context');

select public.switch_workspace(tests.id('personal'));
update public.share_rules set enabled = true where kind in ('my_tasks', 'headline_totals');
select is(public.refresh_shared_items(), 2, 'refresh copies one task and one monthly total');

select results_eq($$select title, priority from public.shared_items where kind = 'my_tasks'$$,
                  $$values ('Shoot reel'::text, 'high'::text)$$, 'task copy has title and priority only');
select is((select amount from public.shared_items where kind = 'headline_totals'), 3500.00::numeric,
          'totals copy is a single revenue number for the month');
select is((select count(*) from public.shared_items where title ilike '%client%'), 0::bigint,
          'no client names in shared copies');
select throws_ok($$insert into public.shared_items (workspace_id, rule_id, kind, title) select workspace_id, id, kind, 'x' from public.share_rules limit 1$$,
                 '42501', null, 'shared items cannot be written directly');

-- Turning a rule off deletes its copies.
update public.share_rules set enabled = false where kind = 'my_tasks';
select public.refresh_shared_items();
select is((select count(*) from public.shared_items where kind = 'my_tasks'), 0::bigint,
          'disabling a rule removes its copies');

-- Still no path from personal into agency data.
select is((select count(*) from public.tasks), 0::bigint, 'personal context still sees no agency tasks');
reset role;

select * from finish();
