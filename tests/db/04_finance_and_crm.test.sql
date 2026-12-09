-- §9 test 3 and §10: non-founders get zero rows from finance and CRM.
select plan(12);

set local role authenticated;

select set_config('request.jwt.claims', tests.claims('lead_s'), true);
select is((select count(*) from public.finance_entries), 0::bigint, 'lead: zero finance entries');
select is((select count(*) from public.crm_contacts),    0::bigint, 'lead: zero CRM contacts');
select is((select count(*) from public.crm_deals),       0::bigint, 'lead: zero CRM deals');

select set_config('request.jwt.claims', tests.claims('member'), true);
select is((select count(*) from public.invoices),        0::bigint, 'member: zero invoices');
select is((select count(*) from public.invoice_status_v), 0::bigint, 'member: zero invoice statuses');
select is((select count(*) from public.finance_entries), 0::bigint, 'member: zero finance entries');
select is((select count(*) from public.crm_contacts),    0::bigint, 'member: zero CRM contacts');
select throws_ok(format($$insert into public.finance_entries (workspace_id, kind, amount, date) values (%L, 'cost', 1, current_date)$$,
                        tests.id('agency')), '42501', null, 'member cannot write finance entries');

select set_config('request.jwt.claims', tests.claims('owner'), true);
select is((select count(*) from public.invoices),        2::bigint, 'founder sees invoices');
select is((select count(*) from public.finance_entries), 3::bigint, 'founder sees finance entries');
select is((select count(*) from public.crm_contacts),    1::bigint, 'founder sees CRM');

-- Finance cannot be written into the personal workspace.
reset role;
select throws_ok(format($$insert into public.finance_entries (workspace_id, kind, amount, date) values (%L, 'cost', 1, current_date)$$,
                        tests.id('personal')), '23514', null, 'agency finance rows cannot live in the personal workspace');

select * from finish();
