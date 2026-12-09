-- §9 test 4 and 5: the active-workspace safeguard.
select plan(14);

-- No session claims at all: nothing visible.
set local role authenticated;
select set_config('request.jwt.claims', '', true);
select is((select count(*) from public.clients), 0::bigint, 'anonymous session sees no clients');
select is((select count(*) from public.notes),   0::bigint, 'anonymous session sees no notes');

-- Owner in agency context: personal tables return nothing, even to the owner.
select set_config('request.jwt.claims', tests.claims('owner'), true);
select is((select count(*) from public.clients), 2::bigint, 'owner in agency context sees both clients');
select is((select count(*) from public.notes),   0::bigint, 'owner in agency context sees zero personal notes');
select is((select count(*) from public.knowledge_items where workspace_id = tests.id('personal')), 0::bigint,
          'owner in agency context sees zero personal knowledge');
select is((select count(*) from public.workspaces), 2::bigint, 'owner can still list both workspaces for the switcher');

-- Switch to personal: agency data disappears, personal appears.
select is(public.switch_workspace(tests.id('personal')), tests.id('personal'), 'owner switches to personal workspace');
select is((select count(*) from public.notes),   1::bigint, 'owner in personal context sees the personal note');
select is((select count(*) from public.clients), 0::bigint, 'owner in personal context sees zero clients');
select is((select count(*) from public.invoices), 0::bigint, 'owner in personal context sees zero invoices');

-- A team member cannot switch into the owner's personal workspace.
select set_config('request.jwt.claims', tests.claims('member'), true);
select throws_ok(format('select public.switch_workspace(%L)', tests.id('personal')),
                 '42501', 'not a member of this workspace', 'member cannot switch into the personal workspace');
select is((select count(*) from public.notes), 0::bigint, 'agency member sees zero personal notes');

-- Session contexts cannot be written directly.
select throws_ok(format('update public.session_contexts set active_workspace_id = %L', tests.id('personal')),
                 '42501', null, 'session context cannot be updated directly');

reset role;
select ok(exists (select 1 from public.audit_events where action = 'switch_workspace'
                  and workspace_id = tests.id('personal') and actor_user_id = tests.id('owner')),
          'workspace switch is audited');

select * from finish();
