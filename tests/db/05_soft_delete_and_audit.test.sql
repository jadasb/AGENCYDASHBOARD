-- §9 tests 7 and 8: soft-deleted rows are invisible; audit rows are append-only.
select plan(9);

set local role authenticated;
select set_config('request.jwt.claims', tests.claims('owner'), true);

-- Soft delete (no RETURNING, as the app does it).
select lives_ok(format('update public.tasks set deleted_at = now() where id = %L', tests.id('T2')),
                'founder can soft-delete a task');
select is((select count(*) from public.tasks where id = tests.id('T2')), 0::bigint, 'soft-deleted task is invisible');
select throws_ok(format('delete from public.tasks where id = %L', tests.id('T1')),
                 '42501', null, 'users cannot hard-delete');

-- Audit is append-only for users ...
select throws_ok('update public.audit_events set action = ''tampered''', '42501', null, 'users cannot update audit rows');
select throws_ok('delete from public.audit_events', '42501', null, 'users cannot delete audit rows');
select throws_ok(format($$insert into public.audit_events (workspace_id, actor_user_id, action, target_type)
                         values (%L, %L, 'forged', 'x')$$, tests.id('agency'), tests.id('lead_s')),
                 '42501', null, 'users cannot write audit events as someone else');
reset role;

-- ... and for the database owner too (trigger), except the retention purge.
select throws_ok('update public.audit_events set action = ''tampered''', '42501', null,
                 'even the table owner cannot update audit rows');
select throws_ok('delete from public.audit_events', '42501', null,
                 'even the table owner cannot delete recent audit rows');

-- Purge removes only soft-deleted rows older than 30 days.
update public.tasks set deleted_at = now() - interval '31 days' where id = tests.id('T2');
select private.purge_expired();
select is((select count(*) from public.tasks where id = tests.id('T2')), 0::bigint,
          'purge removes rows soft-deleted over 30 days ago');

select * from finish();
