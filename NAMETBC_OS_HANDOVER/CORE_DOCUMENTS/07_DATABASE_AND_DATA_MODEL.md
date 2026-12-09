# Database, Data Model and Permissions Design

> **Status: APPROVED — v1.1, 2026-12-09** (v1.0 core plus §11 Second Brain). The owner approved this design after answering the 8 questions in section 10. Any change to it needs owner approval and a changelog entry. Table and column names may be refined during the build, as long as the boundaries and rules stay the same.
>
> Based on confirmed decisions in `../config/MASTER_CONFIG.json`: Supabase (Postgres + Auth + Row-Level Security), one owner login with workspace switching, Founder / Lead / Member roles, finance visible to founders only, one-way agency→personal sharing, 30-day soft delete, 12-month audit log, client portal deferred but designed in from the start.

---

## 1. Design principles

1. **The database enforces access.** Every table has Row-Level Security (RLS) turned on, with no exceptions. The UI hides things for convenience, but RLS is what actually protects the data.
2. **The workspace is the hard boundary.** Every row belongs to exactly one workspace (`workspace_id NOT NULL`). Personal data and agency data never share a table.
3. **Every client-owned row carries a `client_id`.** This is mandatory now, even though the portal comes later, so turning the portal on is a matter of adding policies rather than migrating data.
4. **Internal and client-facing material live in separate tables.** For example, internal comments and client comments are separate tables, not one table with a flag. A forgotten `WHERE` clause or policy can then never leak internal notes.
5. **Users and AI agents act with the same permissions.** Agent tools query the database with the requesting user's session, so RLS applies to them automatically.
6. **Nothing is hard-deleted from the app.** Deleting sets `deleted_at`, and a scheduled job purges rows 30 days later.
7. **The audit log is append-only.** No user can update or delete audit rows. Entries are purged after 12 months.

## 2. The workspace boundary and the owner's single login

The owner has one Supabase account and is a member of two workspaces:

```
            ┌──────────────── owner (one login) ────────────────┐
            │                                                    │
   ┌────────▼─────────┐   one-way, opt-in, audited   ┌───────────▼──────────┐
   │ JA WAR ROOM HQ   │ ◄─────── shared items ─────── │ NAMETBC HQ           │
   │ kind = personal  │                               │ kind = agency        │
   │ members: owner   │                               │ members: owner +team │
   └──────────────────┘                               └──────────┬───────────┘
                                                                 │ owns
                                                      ┌──────────▼───────────┐
                                                      │ clients (tenants)    │
                                                      │ portal later         │
                                                      └──────────────────────┘
```

**The risk to guard against:** the owner can technically see both workspaces. Membership alone would therefore let an agency-context AI agent running on the owner's session read personal data.

**Proposed safeguard: active-workspace context.**
- Supabase JWTs carry a `session_id`. A table `session_contexts(session_id, user_id, active_workspace_id)` records which workspace each session is currently in.
- Switching workspace calls a server action that verifies membership, updates this row and writes an audit event.
- Every RLS policy requires **both** membership of the row's workspace **and** that the row's workspace is the session's active workspace.
- **Result:** while the owner is in NAMETBC HQ, personal tables return nothing, even to the owner. That includes AI agents running on that session.
- Shared business items reach the personal workspace only as copies in `shared_items`, described in section 6.

## 3. Entity overview (ERD, core entities)

```mermaid
erDiagram
  users ||--o{ workspace_members : has
  workspaces ||--o{ workspace_members : has
  workspaces ||--o{ departments : has
  departments ||--o{ department_members : has
  users ||--o{ department_members : in
  workspaces ||--o{ clients : "agency owns"
  departments ||--o{ clients : "owns account"
  clients ||--o{ client_contacts : "portal later"
  clients ||--o{ projects : has
  services ||--o{ projects : categorises
  projects ||--o{ project_members : staffed_by
  projects ||--o{ tasks : has
  services ||--o{ tasks : "or categorised by"
  tasks ||--o{ task_assignees : assigned
  projects ||--o{ content_items : has
  content_items ||--o{ content_versions : has
  content_versions ||--o{ internal_comments : "internal only"
  content_versions ||--o{ client_feedback : "portal later"
  content_versions ||--o{ approvals : has
  clients ||--o{ reports : has
  clients ||--o{ invoices : billed
  clients ||--o{ file_refs : has
  workspaces ||--o{ integrations : has
  workspaces ||--o{ audit_events : logs
  workspaces ||--o{ shared_items : "personal receives"
```

## 4. Tables by domain

All tables have `id uuid` (primary key), `created_at` and `updated_at`. Mutable tables also have `deleted_at`. Postgres enums are listed in brackets.

### 4.1 Identity and workspaces (shared)
| Table | Key columns | Notes |
|---|---|---|
| `profiles` | `user_id` (→ auth.users), `display_name`, `avatar_url`, `user_kind` [internal, client_contact] | One profile per login. Client contacts are a separate kind. |
| `workspaces` | `kind` [personal, agency], `name`, `owner_user_id` | Two rows at launch. |
| `workspace_members` | `workspace_id`, `user_id`, `role` [owner, founder, lead, member] | A personal workspace allows only `owner`, enforced by a check constraint and trigger. |
| `departments` | `workspace_id`, `name` | Agency only. Seeded with: **Social & Content**, **Paid Media & Growth**, **Brand, PR & Talent**. Editable. |
| `department_members` | `department_id`, `user_id`, `is_lead` | Defines what a lead can see. One person **may belong to several departments**. |
| `session_contexts` | `session_id`, `user_id`, `active_workspace_id` | See section 2. |

### 4.2 Agency core (NAMETBC HQ)
| Table | Key columns | Notes |
|---|---|---|
| `clients` | `workspace_id`, `department_id`, `name`, `status`, `storage_provider` [dropbox, google_drive], `storage_root_ref` | **Tenant root.** |
| `client_contacts` | `client_id`, `user_id` (nullable until invited), `name`, `email`, `portal_enabled` | Data only for now. Portal access later. |
| `services` | `workspace_id`, `name` | The 10 agency services. Editable. |
| `projects` | `workspace_id`, `client_id`, `service_id`, `department_id`, `name`, `status`, `start_date`, `due_date` | All dates are set manually. Nothing generates them automatically. |
| `project_members` | `project_id`, `user_id` | Defines what a member can see. |
| `tasks` | `workspace_id`, `client_id`, `project_id?`, `service_id?`, `title`, `status`, `stage`, `priority`, `due_at` | A check constraint requires a project or a service category. |
| `task_assignees` | `task_id`, `user_id` | Assigned manually only. |
| `crm_contacts`, `crm_deals` | `workspace_id`, `client_id?`, … | Prospects have no `client_id` until they convert. **The pipeline is visible to founders only.** |
| `knowledge_articles` | `workspace_id`, `department_id?`, `title`, `body` | |

### 4.3 Production, content and approvals
| Table | Key columns | Notes |
|---|---|---|
| `content_items` | `workspace_id`, `client_id`, `project_id`, `title`, `platform`, `scheduled_for?`, `stage` [brief, internal_review, client_review, amendments, approved, date_confirmed, shot, post_production, edit_internal_review, edit_client_review, edit_amendments, final_approved, scheduled, published] (updated 2026-12-09 from design interview; editable via a `content_stages` settings table) | |
| `content_versions` | `content_item_id`, `client_id`, `version_no`, `file_ref_id`, `caption` | Each new edit adds a version. |
| `internal_comments` | `content_version_id`, `client_id`, `author_id`, `body`, `timecode_ms?` | **Never readable by client contacts.** |
| `client_feedback` | `content_version_id`, `client_id`, `contact_id`, `body`, `timecode_ms?` | For timestamped video feedback. Portal phase. |
| `approvals` | `content_version_id`, `client_id`, `decision` [approved, amendments_requested], `decided_by`, `decided_at` | |
| `client_visibility` | `client_id`, `object_type`, `object_id`, `visible`, `approved_by`, `approved_at` | Explicit gate that controls what a client could see. |

### 4.4 Reporting and analytics
| Table | Key columns | Notes |
|---|---|---|
| `analytics_sources` | `workspace_id`, `client_id`, `integration_id`, `platform`, `account_ref` | |
| `metric_snapshots` | `client_id`, `source_id`, `metric_key`, `period_start`, `period_end`, `value`, `synced_at` | Stores the source and sync time with every value. |
| `metric_definitions` | `workspace_id`, `key`, `label`, `definition`, `client_visible_default` | Metrics are editable, not a locked list. |
| `reports` | `workspace_id`, `client_id`, `period`, `status` [draft, in_review, approved, released], `generated_by` [user, ai], `approved_by?` | A client can only ever see `released`. Releasing requires approval. |

### 4.5 Finance (founders only)
| Table | Key columns | Notes |
|---|---|---|
| `invoices` | `workspace_id`, `client_id`, `number`, `issue_date`, `due_date`, `amount`, `currency`, `status` [draft, sent, paid, overdue, void], `paid_at?` | Tracking only. No payments are taken. |
| `finance_entries` | `workspace_id`, `client_id?`, `kind` [revenue, cost], `category`, `amount`, `currency`, `date` | Basis for margins and profitability. |
| `accounting_links` | `invoice_id`, `provider`, `external_id` | Placeholder for a future accounting provider. |
| `invoice_status_v` (view) | `invoice_id`, `client_id`, `number`, `due_date`, `status` | **No amounts.** Leads can read it for clients in their departments. RLS works on whole rows, not columns, so the base `invoices` table stays founders-only and leads read this restricted view instead. |

### 4.6 Files, integrations and AI
| Table | Key columns | Notes |
|---|---|---|
| `file_refs` | `workspace_id`, `client_id?`, `provider` [dropbox, google_drive, internal], `external_id`, `path`, `permission_meta`, `revoked_at?` | A reference to a file in Dropbox or Drive. No copy is stored. |
| `documents` | `workspace_id`, `client_id?`, `kind` [contract, brand_asset, other], `storage_path` | Private Supabase Storage bucket at `/{workspace_id}/…`, protected by storage RLS. |
| `integrations` | `workspace_id`, `provider`, `status` [not_connected, connected, error, revoked], `scopes`, `last_sync_at`, `vault_secret_id` | **Tokens are stored in Supabase Vault, never in table columns.** |
| `ai_agents` | `workspace_id`, `key`, `purpose`, `status` | The registry. It stays "proposed" until the owner approves it. |
| `ai_agent_tools` | `agent_id`, `tool_key`, `requires_approval` | Allowlist of tools per agent. |
| `ai_runs` | `workspace_id`, `user_id`, `agent_id`, `input`, `outcome`, `error?` | |
| `approval_requests` | `workspace_id`, `requested_by` [user/agent], `action_type`, `payload`, `impact`, `status` [pending, approved, rejected, executed, failed], `decided_by?` | The approval queue. |

### 4.7 Personal (JA WAR ROOM HQ) — owner only
`personal_events`, `personal_tasks`, `fin_accounts`, `fin_transactions`, `investments`, `net_worth_snapshots`, `health_logs`, `goals`, `notes`, `trips`, `bookings`, plus `shared_items` (section 6).
These tables are placeholders until the personal module discovery. Every one has `workspace_id` pointing at the personal workspace.

### 4.8 Audit
`audit_events`: `workspace_id`, `actor_user_id`, `actor_agent_id?`, `action`, `target_type`, `target_id`, `approval_request_id?`, `metadata`, `occurred_at`.
- Users can only insert. No user can update or delete rows.
- Database triggers write entries for sensitive tables: permissions, visibility, reports, invoices, integrations, shares and workspace switches.

## 5. Permission rules (what RLS enforces)

Helper functions (`SECURITY DEFINER`, `STABLE`): `active_ws()`, `is_member(ws)`, `role_in(ws)`, `is_founder(ws)`, `can_see_client(client_id)`, `can_see_project(project_id)`.

| Who | Personal tables | Clients / projects / tasks / content | Internal comments | CRM pipeline | Finance | Reports | Settings & permissions |
|---|---|---|---|---|---|---|---|
| **Owner in personal context** | ✅ full | ❌ (shared copies only) | ❌ | ❌ | ❌ | ❌ | personal only |
| **Founder (agency context)** | ❌ | ✅ all | ✅ | ✅ | ✅ | ✅ draft → approve → release | ✅ |
| **Lead** | ❌ | clients in their departments, plus projects they're on | ✅ (visible clients) | ❌ | invoice **status only**, for their departments' clients (`invoice_status_v`) | ✅ draft/review; **can approve and release** for their departments' clients | ❌ |
| **Member** | ❌ | **whole projects** they're on (tasks, content) | ✅ (their projects) | ❌ | ❌ | **read-only** for their projects' reports | ❌ |
| **Client contact (later)** | ❌ | own client only, released/visible rows only | ❌ never | ❌ | own invoices: number, amount, status only | `released` only | ❌ |
| **AI agent** | Same as the requesting user in the current context, further limited by the agent's tool allowlist. Sensitive actions go to `approval_requests`. ||||||| 

Example policy shape (illustrative):
```sql
create policy projects_select on projects for select using (
  workspace_id = active_ws()
  and deleted_at is null
  and can_see_project(id)   -- founder: all; lead: dept clients; member: project_members
);
create policy finance_select on finance_entries for select using (
  workspace_id = active_ws() and is_founder(workspace_id)
);
create policy personal_notes_all on notes for all using (
  workspace_id = active_ws() and role_in(workspace_id) = 'owner'
);
```

## 6. Agency → personal sharing

- `share_rules(agency_workspace_id, personal_workspace_id, kind [my_tasks, my_meetings, headline_totals], enabled, created_by)`. The owner switches each kind on or off.
- A server job copies **only the allowed fields** into `shared_items(personal_workspace_id, kind, source_ref, title, due_at?, starts_at?, priority?, amount?, period?, synced_at)` and logs an audit event.
  - **Tasks:** title, due date, priority.
  - **Meetings:** title, time.
  - **Totals:** a single number per period, for example monthly revenue. No client names or line items.
- The flow is one way only. The personal workspace has no path back into agency data, and turning a rule off deletes its copies.

## 7. Client portal readiness (deferred build)

Already built into this design: `client_id` on every client-owned row, the `client_contacts` table, the `client_visibility` gate, `reports.status = released`, and separate `client_feedback` and `internal_comments` tables.

Turning the portal on later means adding `client_contact` policies, a separate portal login route and tests. No data migration is needed.

## 8. Operations

- **Migrations:** plain SQL migrations managed by the Supabase CLI and stored in the GitHub repo, with generated TypeScript types. **Proposed** over an ORM, because RLS has to be written in SQL anyway.
- **Backups:** a nightly GitHub Action runs `pg_dump`, encrypts the dump and uploads it to a **private Dropbox folder**. It uses a Dropbox app limited to that one folder, and the keys are kept in GitHub Actions secrets. The restore procedure is tested.
- **Purge jobs:** run daily with `pg_cron`. They remove soft-deleted rows older than 30 days and audit rows older than 12 months.
- **Size:** comfortably inside Supabase's free 500 MB at launch scale, because large media stays in Dropbox and Drive.

## 9. Required security tests (pgTAP plus integration tests)

1. A member cannot read clients, projects or tasks they aren't assigned to, including by guessing IDs.
2. A lead cannot read another department's clients.
3. Non-founders get zero rows from finance tables.
4. Agency members get zero rows from personal tables.
5. **The owner in agency context gets zero rows from personal tables**, and the reverse.
6. An AI agent cannot exceed the requesting user's permissions or call tools outside its allowlist.
7. Soft-deleted rows are invisible.
8. Audit rows cannot be updated or deleted.
9. Shared items contain only the allowed fields.
10. *(Portal phase)* A contact cannot read another client's data, internal comments, unreleased reports, finance entries or margins.

## 10. Owner decisions (2026-12-09)

1. **Departments:** Social & Content; Paid Media & Growth; Brand, PR & Talent. One person may belong to several departments.
2. **Member visibility:** members see whole projects they're on.
3. **CRM pipeline:** founders only.
4. **Reports:** members get read-only access to their projects' internal reports.
5. **Report release:** founders, plus leads for their own departments' clients. Every release is logged in the audit trail.
6. **Invoices:** leads see payment status only, with no amounts, for their departments' clients.
7. **Backups:** encrypted, stored nightly in a private Dropbox folder.
8. **Active-workspace safeguard:** approved. While the owner is in the agency workspace, personal data is invisible, including to AI agents acting for the owner.

Added tests: a lead cannot see invoice amounts; a lead cannot release a report for another department's client; non-founders get zero CRM rows.

---

## 11. Second Brain knowledge layer — APPROVED v1.1 (2026-12-09)

Extends v1.0. Every boundary rule above applies unchanged: RLS, the active-workspace safeguard, `client_id` scoping, soft delete and audit.

### 11.1 Which domain an item belongs to
The domain comes from where the item lives, never from a free-text label:
- **Personal Brain:** `workspace.kind = personal`.
- **Business Brain:** `workspace.kind = agency` and `client_id IS NULL`.
- **Client Knowledge:** `workspace.kind = agency` and `client_id IS NOT NULL`.

The orchestrator can only retrieve what RLS returns for the current session, so domains can't mix.

### 11.2 Tables
| Table | Key columns | Notes |
|---|---|---|
| `knowledge_items` | `workspace_id`, `client_id?`, `kind` [note, idea, link, document, reference, decision, sop, brand_guideline, preference, learning], `title`, `body`, `epistemic_status` [verified, user_decision, ai_suggestion, unverified], `visibility` [all_internal, department, founders] (agency only; **default `all_internal`**), `department_id?`, `client_visible` (default false; for the portal later, needs approval), `source_type` [manual, email, web_clip, import_apple_notes, import_gdrive, import_dropbox, ai_approved], `source_ref`, `current_version` | New captures land as `unverified` in an **Inbox**. |
| `knowledge_versions` | `item_id`, `version_no`, `title`, `body`, `epistemic_status`, `changed_by`, `change_reason` | **Append-only.** Every edit adds a version, so nothing is silently overwritten. |
| `decision_records` | `item_id`, `decided_at`, `decided_by`, `rationale`, `supersedes_item_id?`, `project_id?`, `client_id?` | Decision history. An old decision is marked superseded, never deleted. |
| `knowledge_links` | `workspace_id`, `from_item_id`, `to_type` [knowledge_item, profile, crm_contact, client, project, task, document, file_ref], `to_id`, `relation` [about, references, decided_in, supersedes, related], `confirmed` | A trigger rejects links that cross workspaces or clients. |
| `knowledge_tags` / `knowledge_item_tags` | `workspace_id`, `name` | Each workspace has its own tags. |
| `knowledge_chunks` | `item_id`, `workspace_id`, `client_id?`, `chunk_no`, `content`, `embedding vector(n)`, `embedding_model`, `source_hash` | Uses `pgvector`. **RLS mirrors the parent item.** |
| `knowledge_suggestions` | `workspace_id`, `client_id?`, `kind` [new_item, summary, insight, tag, link, filing, update, conflict], `payload`, `status` [pending, accepted, rejected], `decided_by?` | All AI output waits here. **Nothing AI-generated becomes knowledge without approval.** |
| `capture_addresses` | `workspace_id`, `user_id`, `address_token`, `active` | **A separate forwarding address per workspace**, so a forwarded email can only land in one domain. |
| `index_sources` | `workspace_id`, `client_id?`, `provider` [gdrive, dropbox, apple_notes_export], `root_ref`, `last_indexed_at`, `status` | Settings for imports and indexing. |
| `review_digests` | `workspace_id`, `week_of`, `items` | Weekly maintenance list: stale, conflicting and unverified items. |

### 11.3 Retrieval
- **Hybrid search:** Postgres full-text search plus vector similarity, run through a `SECURITY INVOKER` function so RLS applies.
- Every result returns its source, `epistemic_status`, date and version. AI answers **must cite** the items they used.
- In the agency workspace, retrieval also respects `visibility` (founders / department / all internal) and `can_see_client()`.

### 11.4 Indexing external documents
- Google Drive and Dropbox documents are indexed **by reference**. The OS stores extracted text chunks and embeddings for search, not copies of the files.
- When a file changes, it's re-indexed using `source_hash`. When access is revoked or the file is deleted, its chunks are removed.
- Text extracted from files is still a copy of their content. It's protected by the same RLS and purge rules.

### 11.5 Capacity note
Supabase's free 500 MB is plenty for notes. Indexing large Drive or Dropbox libraries adds roughly 4–6 KB per chunk, so a big import may mean upgrading to Supabase Pro (+$25/month) sooner. Check before running bulk imports.

### 11.6 Extra security tests
1. Personal knowledge chunks never appear in agency-context retrieval, even for the owner.
2. A client's knowledge never appears in retrieval for users who can't see that client.
3. `founders`-visibility items are hidden from leads and members.
4. A forwarded email to the business capture address can never create a personal item, and vice versa.
5. AI output stays in `knowledge_suggestions` until it's accepted.
6. Links can't cross workspaces or clients.
7. Rows in `knowledge_versions` can't be updated or deleted.


## 12. Implementation notes (Phase 1)

How the approved design was built, and where it differs. Migrations live in `supabase/migrations/`; tests in `tests/db/`.

- **Helpers live in a `private` schema** that the API does not expose. Policies call `private.in_ctx(ws)`, which needs both membership and the session's active workspace (`session_contexts`, keyed by the JWT `session_id`).
- **Composite foreign keys** (`id, workspace_id[, client_id]`) stop child rows from pointing across workspaces or clients. Triggers enforce which tables belong to agency or personal workspaces.
- **Soft delete:** users cannot `DELETE`. Postgres checks an update's new row against read policies, so read policies use `private.live(deleted_at)`: the row stays visible only inside the transaction that deleted it, then disappears. `private.purge_expired()` removes rows soft-deleted over 30 days ago and audit rows over 12 months old (nightly, via pg_cron where available).
- **Audit and knowledge versions are append-only** (trigger blocks update and delete, apart from the retention purge). Audit rows record which columns changed, never their values.
- **Reports** gained an optional `project_id`; members read reports through their projects.
- **`knowledge_articles`** from v1.0 is folded into `knowledge_items`.
- **Embedding vectors** are stored untyped until the embeddings provider (and so the dimension) is chosen.
- **Open sign-up is off.** Accounts are invited; `private.bootstrap_owner()` creates both workspaces, departments, services, content stages, proposed agents (all `proposed`, none active) and disabled sharing rules.
- **Invoice status for leads** comes from `invoice_status_v`, which has no amount column.
