-- §11.6: Second Brain boundaries.
select plan(15);

set local role authenticated;

-- 1. Personal knowledge never appears in agency retrieval, even for the owner.
select set_config('request.jwt.claims', tests.claims('owner'), true);
select is((select count(*) from public.search_knowledge('pineapple') where id = tests.id('K1')), 0::bigint,
          'owner search in agency context excludes personal knowledge');
select is((select count(*) from public.knowledge_chunks where item_id = tests.id('K1')), 0::bigint,
          'owner in agency context sees no personal chunks');
select is((select count(*) from public.search_knowledge('pineapple')), 4::bigint, 'founder finds all 4 agency items');

select public.switch_workspace(tests.id('personal'));
select results_eq($$select id from public.search_knowledge('pineapple')$$, format('values (%L::uuid)', tests.id('K1')),
                  'owner search in personal context returns only personal knowledge');

-- 2. Client knowledge only for users who can see that client.
select set_config('request.jwt.claims', tests.claims('lead_s'), true);
select is((select count(*) from public.search_knowledge('pineapple') where id = tests.id('K4')), 0::bigint,
          'Social lead cannot retrieve Client Two knowledge');
select is((select count(*) from public.knowledge_chunks where item_id = tests.id('K4')), 0::bigint,
          'Social lead cannot read Client Two chunks');

-- 3. Founders-only items are hidden from leads and members; department items from other departments.
select is((select count(*) from public.knowledge_items where id = tests.id('K3')), 0::bigint, 'lead cannot see founders-only item');
select set_config('request.jwt.claims', tests.claims('member'), true);
select is((select count(*) from public.knowledge_items where id = tests.id('K3')), 0::bigint, 'member cannot see founders-only item');
select is((select count(*) from public.knowledge_items where id = tests.id('K5')), 1::bigint, 'Social member sees Social department item');
select set_config('request.jwt.claims', tests.claims('lead_p'), true);
select is((select count(*) from public.knowledge_items where id = tests.id('K5')), 0::bigint, 'Paid lead cannot see Social department item');

-- 4. Capture addresses land in exactly one domain.
reset role;
create temp table cap on commit drop as
  select 'b' as k, public.ingest_capture('business-token', 'Fwd: brief', 'body') as id
  union all select 'p', public.ingest_capture('personal-token', 'Fwd: receipt', 'body');
select is((select workspace_id from public.knowledge_items where id = (select id from cap where k = 'b')),
          tests.id('agency'), 'business capture address creates a business item');
select is((select workspace_id from public.knowledge_items where id = (select id from cap where k = 'p')),
          tests.id('personal'), 'personal capture address creates a personal item');

-- 5. AI output stays in suggestions until accepted.
set local role authenticated;
select set_config('request.jwt.claims', tests.claims('member'), true);
select throws_ok(format($$insert into public.knowledge_items (workspace_id, title, source_type) values (%L, 'AI wrote this', 'ai_approved')$$,
                        tests.id('agency')), '42501', null, 'AI output cannot be written straight into knowledge');

-- 6. Links cannot cross clients.
reset role;
select throws_ok(format($$insert into public.knowledge_links (workspace_id, from_item_id, to_type, to_id) values (%L, %L, 'client', %L)$$,
                        tests.id('agency'), tests.id('K4'), tests.id('C1')),
                 '23514', 'knowledge links cannot cross clients', 'links cannot cross clients');

-- 7. Versions are append-only.
select throws_ok(format($$update public.knowledge_versions set body = 'rewritten' where item_id = %L$$, tests.id('K2')),
                 '42501', null, 'knowledge versions cannot be rewritten');

select * from finish();
