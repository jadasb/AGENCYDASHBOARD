# Changelog

## 2026-12-09 — Phase 2 visual shell (in progress, branch `phase-1/foundation`)
- **Built:** shared shell for JA WAR ROOM HQ (`/personal`) and NAMETBC HQ (`/agency`): sidebar plus top bar, workspace switcher, ⌘K command bar, home dashboards with rearrangeable widgets, a large animated AI orb on home and a small floating orb everywhere else. All 7 orb states work. Light and dark themes follow the system setting. The layout works on mobile.
- **Built:** a placeholder page for every module, naming the phase it arrives in. CRM and Finance show as locked to non-founders, and the database enforces the same rule.
- **Honest empty states:** widgets show "Not connected" with what each will hold. No sample figures anywhere. The assistant replies that it isn't connected yet and sends nothing anywhere.
- **Preview mode:** with no Supabase settings, local development shows the empty shell with a "Preview" banner. Production builds never use it.
- **Provisional:** derived colour shades for surfaces and contrast (marked "derived" in `src/app/globals.css`); widget order is saved in the browser until profile preferences exist; the assistant is called "Assistant" until names are chosen; the brand mark is a placeholder gradient until logos exist.

## 2026-12-09 — Phase 1 foundation (in progress, branch `phase-1/foundation`)
- **Built:** Next.js 16 + Supabase scaffold in the `00. MASTER OS DOCS` folder (repo root). Nine SQL migrations in `supabase/migrations/` cover identity, workspaces, the active-workspace safeguard, audit, agency core, content and reporting, finance, files and AI, personal modules and sharing, Second Brain, grants, purge and owner bootstrap.
- **Built:** 8 pgTAP security test files (97 checks) in `tests/db/`. Run with `npm run test:db` (local Postgres in WASM) or `npm run test:db -- --remote` (dev Supabase project). All 97 pass locally; they have not yet run on Supabase.
- **Built:** email sign-in link (invite-only, no open sign-up), session-refresh proxy, and a minimal home page that shows the active workspace and switches between JA WAR ROOM HQ and NAMETBC HQ.
- **Implementation refinements to data model v1.1** (see 07 §12): reports gained an optional `project_id`; `knowledge_articles` folded into `knowledge_items`; embedding dimension deferred; open sign-up disabled; owner is `founder` in the agency workspace and `owner` in the personal one; soft-deleted rows are hidden by `private.live()`.
- **Open:** sign-in method (email link used as the default for now; passwords, passkeys or Google can be added).

## 2026-12-09 — Agent registry
- **Confirmed:** all 6 proposed agency agents (Operations, Project Management, Production, Client Services, Growth & Marketing, Finance [founders only]) plus a business orchestrator; a single personal chief of staff.
- **Confirmed:** instructed internal actions run with undo; founders + leads (own departments) approve; all internal users can use AI; nudges in-app only; tiered models with an Opus ceiling; ~$20/month AI budget.
- **Provisional:** AI budget cap behaviour (alerts at 50/80%; at 100%, pause automatic jobs and use the small tier for chat).

## 2026-12-09 — Second Brain discovery and data model v1.1
- **Confirmed:** capture through quick capture, email forwarding (one address per workspace) and link saving. AI suggests filing and you confirm. Surfacing happens in context and in briefings. Imports: Apple Notes, Google Drive, Dropbox. All domains may be processed by AI APIs but never mixed. AI output is saved only on approval. Weekly review digest. Business Brain is visible to all internal users by default.
- **Approved:** data model v1.1, §11 knowledge layer (items, versions, decision records, links, pgvector chunks under RLS, suggestions queue, capture addresses, index sources, review digests).
- **Open:** embeddings provider (decide at build time).

## 2026-12-09 — Second Brain added
- **Added (confirmed requirement):** Second Brain & Universal Knowledge Management across all three environments. Personal, business and client-knowledge domains; permission-aware AI retrieval; epistemic status labels; version history. See `CORE_DOCUMENTS/11_SECOND_BRAIN_AND_KNOWLEDGE.md`.
- **Changed:** the personal notes and agency knowledge-base modules become views of the Second Brain.

## 2026-12-09 — Design interview (personal + agency)
- **Confirmed:** the OS identity is separate from the agency brand. Inter only; the theme follows the system setting.
- **Changed:** NAMETBC HQ accents go from blue + pink to orange + brown (espresso `#2B1A12`, orange `#E2621B`, cream `#F3E9DC`; DARE colours only, no name).
- **Confirmed:** JA WAR ROOM HQ tokens: lipstick red `#B5180F`, oxblood `#6E1A1C`, dusty rose `#C98B8F`, bone `#EEEAE3`, ink `#0E0E0E`.
- **Confirmed:** home widgets for both workspaces; personal AI morning brief and evening wrap; separate assistant names (still to choose).
- **Changed:** content stages are now Brief → … → Post production → edit review loop → Scheduled → Published (data model updated).
- **Added (feasibility to verify):** Apple Health, MyFitnessPal, Everfit, iCloud Calendar, investing-dashboard link, WhatsApp, Google Sheets import.
- **Open:** client portal colours (revisit at build).

## 2026-12-09 — Data model approved (v1.0)
- **Confirmed:** departments (Social & Content; Paid Media & Growth; Brand, PR & Talent), multi-department membership; members see whole projects; CRM founders-only; members read-only reports; founders + leads release reports for own departments; leads see invoice status only; nightly encrypted backups to private Dropbox; active-workspace safeguard.

## 2026-12-09 — Data model draft
- **Proposed:** database, data model and permissions design v0.1 in `CORE_DOCUMENTS/07_DATABASE_AND_DATA_MODEL.md` (awaiting approval; 8 open questions).

## 2026-12-09 — Roles, sharing, retention
- **Confirmed:** agency roles Founder / Lead / Member; finance founders-only.
- **Confirmed:** agency→personal sharing of own tasks/deadlines, own meetings and headline financial totals (one-way, opt-in, audited).
- **Confirmed:** 30-day soft-delete; 12-month audit log.

## 2026-12-09 — Stack approved
- **Confirmed:** Option A: Next.js/TypeScript, Supabase (Free at launch), Vercel Pro, Claude API, Vitest/Playwright, Sentry free. ~$20/month. Nightly backup job required.

## 2026-12-09 — Phase 0 discovery, batch 2
- **Changed:** development sequence now focuses on JA WAR ROOM HQ + NAMETBC HQ. The client portal build is deferred but stays designed-in (tenant-ready architecture). Replaces "visual shell for all three environments".
- **Removed:** Stripe integration. The OS takes no payments and does no e-signing. Kept: finance tracking, invoice payment status, contract file storage.
- **Confirmed:** UAE hosting only if free/near-free (cost wins); infrastructure ≤ ~$25/month excluding AI; built by owner with Claude only; GitHub private repo.

## 2026-12-09 — Phase 0 discovery, batch 1
- Confirmed Image 10 orb reference: blue/violet particle-ribbon sphere in `../REFERENCE IMAGERY/` (file `nuH9ArfS….jpeg`).
- Confirmed identity model: one owner login with workspace switching between JA WAR ROOM HQ and NAMETBC HQ; client portal identities remain separate.
- Recorded hosting preference (proposed): UAE region, free or minimal cost. Hard-vs-soft residency requirement still open.
- Confirmed launch scale: owner + fewer than 5 agency team members, fewer than 10 client organisations.

## 2026-12-09 — Initial handover package
- Consolidated confirmed product requirements for JA WAR ROOM HQ, NAMETBC HQ and NAMETBC CLIENT PORTAL.
- Added initial architecture, AI, integrations, design, database outline and project-state configuration.
- Marked unresolved decisions as open or proposed rather than inventing answers.
