#!/usr/bin/env node
// Runs the database security tests (pgTAP).
//
//   npm run test:db            -> local, in-process Postgres (PGlite) + Supabase shim
//   npm run test:db -- --remote -> against DATABASE_URL (the Supabase *dev* project),
//                                  where migrations were applied with `supabase db push`.
//
// Each test file runs inside its own transaction together with the fixtures and
// is rolled back, so nothing is left behind on the remote dev database.

import { readFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const migrationsDir = join(root, 'supabase', 'migrations');
const testsDir = join(root, 'tests', 'db');
const remote = process.argv.includes('--remote');
const only = process.argv.find((a) => a.startsWith('--only='))?.slice(7);

const read = (p) => readFileSync(p, 'utf8');
const sqlFiles = (dir, suffix) => readdirSync(dir).filter((f) => f.endsWith(suffix)).sort();

async function makeLocal() {
  const { PGlite } = await import('@electric-sql/pglite');
  const { pgtap } = await import('@electric-sql/pglite-pgtap');
  const { vector } = await import('@electric-sql/pglite-pgvector');
  const { pgcrypto } = await import('@electric-sql/pglite/contrib/pgcrypto');
  const db = new PGlite({ extensions: { pgtap, vector, pgcrypto } });
  await db.exec(read(join(testsDir, 'supabase-shim.sql')));
  for (const f of sqlFiles(migrationsDir, '.sql')) {
    try {
      await db.exec(read(join(migrationsDir, f)));
    } catch (e) {
      throw new Error(`migration ${f} failed: ${e.message}`);
    }
  }
  await db.exec('create extension if not exists pgtap;');
  return {
    run: async (sql) => (await db.exec(sql)).flatMap((r) => r.rows ?? []),
    close: () => db.close(),
  };
}

async function makeRemote() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error('DATABASE_URL is not set (use the dev project connection string in .env.local)');
  if (/prod/i.test(url) && !process.argv.includes('--i-know-this-is-not-prod')) {
    throw new Error('DATABASE_URL looks like production. Tests must run against the dev project.');
  }
  const pg = (await import('pg')).default;
  const client = new pg.Client({ connectionString: url, ssl: { rejectUnauthorized: false } });
  await client.connect();
  await client.query('create extension if not exists pgtap with schema extensions;');
  return {
    run: async (sql) => {
      const res = await client.query(sql);
      return (Array.isArray(res) ? res : [res]).flatMap((r) => r.rows ?? []);
    },
    close: () => client.end(),
  };
}

const db = remote ? await makeRemote() : await makeLocal();
const fixtures = read(join(testsDir, 'fixtures.sql'));
let failed = 0;
let passed = 0;

for (const f of sqlFiles(testsDir, '.test.sql')) {
  if (only && !f.includes(only)) continue;
  let lines = [];
  try {
    const rows = await db.run(`begin;\nset local search_path = public, extensions;\n${fixtures}\n${read(join(testsDir, f))}\n`);
    lines = rows.flatMap((r) => Object.values(r)).filter((v) => typeof v === 'string').flatMap((v) => v.split('\n'));
  } catch (e) {
    lines = [`not ok - ${f} crashed: ${e.message}`];
  } finally {
    await db.run('rollback;').catch(() => {});
  }
  const bad = lines.filter((l) => /^not ok/.test(l) || /^# Looks like/.test(l));
  const ok = lines.filter((l) => /^ok /.test(l)).length;
  passed += ok;
  if (bad.length) {
    failed += bad.length;
    console.log(`✗ ${f} (${ok} passed)`);
    for (const l of lines.filter((l) => /^not ok|^#/.test(l))) console.log(`    ${l}`);
  } else {
    console.log(`✓ ${f} (${ok} passed)`);
  }
}

await db.close();
console.log(`\n${passed} passed, ${failed} failing lines${remote ? ' (remote dev database)' : ' (local PGlite)'}`);
process.exit(failed ? 1 : 0);
