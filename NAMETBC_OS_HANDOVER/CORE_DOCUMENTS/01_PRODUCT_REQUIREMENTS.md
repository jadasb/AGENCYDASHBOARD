# Product Requirements Document (working)

## Product
One integrated application with three separated workspaces: JA WAR ROOM HQ, NAMETBC HQ and NAMETBC CLIENT PORTAL.

## Core outcomes
- Give the owner a private personal OS.
- Give the agency one internal operational system.
- Give clients a curated portal for content review, project visibility, approved reporting and invoices.
- Provide a permissioned central AI orchestrator with specialist agents.
- Preserve strict personal-data and client-tenant boundaries.

## Confirmed constraints
See `../config/MASTER_CONFIG.json` for the canonical configuration. Important constraints include manual control of deadlines and assignments; no automatic workflow generation without instruction; client reports require internal approval; no client portal AI; no client website editing/integration; client asset downloads through Dropbox; accounting provider undecided.

## JA WAR ROOM HQ — discovery answers (confirmed 2026-12-09)
- **Home screen** (around the orb): today's agenda and tasks (including shared agency deadlines), money snapshot, health and fitness, goals progress.
- **Personal AI:** a morning brief and an evening wrap. It gets its own name, still to be chosen.
- **Finance data:** manual entry, CSV import, and a link to the existing investing dashboard (`Desktop/CLAUDE/01. JADA/01. INVESTING DASHBOARD`).
- **Health data:** Apple Health (via an iOS Shortcut or export, because web apps can't read HealthKit directly), MyFitnessPal, Everfit and manual logging. Whether each one is possible still needs checking.
- **Calendar:** Apple iCloud Calendar. The connection approach still needs checking.

## NAMETBC HQ — discovery answers (confirmed 2026-12-09)
- **Command Centre:** deadlines and team workload, content pipeline and approvals, client overview, finance snapshot (founders only).
- **Content stages** (editable): Brief → Internal review → Client review → Amendments → Approved → Date confirmed → Shot → Post production → Edit internal review → Edit client review → Edit amendments → Final approved → Scheduled → Published.
- **Business AI first jobs:** draft client reports (approval needed before release), status summaries, draft captions and copy, internal nudges (no external messages without approval). It gets its own name, still to be chosen.
- **Tools:** task management runs natively in the OS, with an external task tool possible later. Import from Google Sheets and Drive. WhatsApp integration still needs checking.

## Discovery still required
Interview the user on each environment's detailed module requirements, tone, workflows, roles, data fields, dashboard widgets, acceptance criteria and visual details before implementation.
