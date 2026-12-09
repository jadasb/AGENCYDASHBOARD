-- §9 test 6: an AI agent cannot exceed the user's permissions or call tools
-- outside its allowlist; sensitive approvals follow the approver rules.
select plan(12);

set local role authenticated;
select set_config('request.jwt.claims', tests.claims('member'), true);

select is(public.check_agent_tool('production', 'content.read'), 'allowed', 'allowlisted tool is allowed');
select is(public.check_agent_tool('production', 'content.update_stage'), 'needs_approval', 'sensitive tool needs approval');
select throws_ok($$select public.check_agent_tool('production', 'finance.read')$$, '42501', null,
                 'tool outside the allowlist is refused');
select throws_ok($$select public.check_agent_tool('finance', 'finance.read')$$, '42501', null,
                 'finance agent is unavailable to non-founders');
select throws_ok($$select public.check_agent_tool('chief_of_staff', 'notes.read')$$, '42501', null,
                 'personal agent is unavailable in agency context');
select is((select count(*) from public.ai_agents where key = 'finance'), 0::bigint, 'member cannot see the finance agent');

-- Same data as the user: an agent running for the member sees what the member sees.
select is((select count(*) from public.tasks), 1::bigint, 'agent on member session sees only the member''s tasks');

-- Approvals
select lives_ok(format($$insert into public.approval_requests (workspace_id, client_id, action_type, payload)
                        values (%L, %L, 'content.update_stage', '{}')$$, tests.id('agency'), tests.id('C1')),
                'member can request approval');
select throws_ok($$select public.decide_approval((select id from public.approval_requests limit 1), true)$$,
                 '42501', null, 'member cannot approve');

select set_config('request.jwt.claims', tests.claims('lead_s'), true);
select is(public.decide_approval((select id from public.approval_requests where action_type = 'content.update_stage'), true)::text,
          'approved', 'lead approves for their department''s client');

reset role;
insert into public.approval_requests (workspace_id, client_id, requested_by_user, action_type)
values (tests.id('agency'), tests.id('C1'), tests.id('member'), 'finance.mark_paid');
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('lead_s'), true);
select throws_ok($$select public.decide_approval((select id from public.approval_requests where action_type = 'finance.mark_paid'), true)$$,
                 '42501', null, 'lead cannot approve finance actions');
select set_config('request.jwt.claims', tests.claims('owner'), true);
select is(public.decide_approval((select id from public.approval_requests where action_type = 'finance.mark_paid'), true)::text,
          'approved', 'founder approves finance actions');
reset role;

select * from finish();
