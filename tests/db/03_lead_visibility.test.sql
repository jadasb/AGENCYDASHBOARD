-- §9 test 2 and §10 added tests: leads see their departments' clients only,
-- invoice status without amounts, and can release reports only for their clients.
select plan(13);

set local role authenticated;
select set_config('request.jwt.claims', tests.claims('lead_s'), true);

select results_eq('select id from public.clients', format('values (%L::uuid)', tests.id('C1')),
                  'Social lead sees only the Social client');
select is((select count(*) from public.projects), 2::bigint, 'Social lead sees both C1 projects');
select is((select count(*) from public.tasks where client_id = tests.id('C2')), 0::bigint,
          'Social lead sees no tasks of the Paid client');

-- Invoices: status only.
select is((select count(*) from public.invoices), 0::bigint, 'lead gets zero rows from invoices (amounts)');
select results_eq('select invoice_id from public.invoice_status_v', format('values (%L::uuid)', tests.id('I1')),
                  'lead sees invoice status for their client only');
select hasnt_column('public', 'invoice_status_v', 'amount', 'invoice_status_v exposes no amount column');
select is((select status::text from public.invoice_status_v), 'sent', 'lead sees the invoice status');

-- Reports: release own department's client report; not another department's.
select lives_ok(format($$update public.reports set status = 'released' where id = %L$$, tests.id('R1')),
                'Social lead can release a report for their client');
update public.reports set status = 'released' where id = tests.id('R2');
reset role;
select is((select status::text from public.reports where id = tests.id('R2')), 'draft',
          'Social lead cannot release a report for another department''s client');
select is((select released_by from public.reports where id = tests.id('R1')), tests.id('lead_s'),
          'release is stamped with the acting lead');
select ok(exists (select 1 from public.audit_events where target_id = tests.id('R1') and target_type = 'reports'
                  and actor_user_id = tests.id('lead_s')), 'report release is audited');

-- Leads cannot manage permissions.
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('lead_s'), true);
select throws_ok(format($$insert into public.workspace_members (workspace_id, user_id, role) values (%L, %L, 'founder')$$,
                        tests.id('agency'), tests.id('lead_s')),
                 '42501', null, 'lead cannot grant roles');

-- Paid lead sees the other side.
select set_config('request.jwt.claims', tests.claims('lead_p'), true);
select results_eq('select id from public.clients', format('values (%L::uuid)', tests.id('C2')),
                  'Paid lead sees only the Paid client');
reset role;

select * from finish();
