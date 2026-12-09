# Second Brain & Universal Knowledge Management

> **Requirement status: CONFIRMED (owner-supplied, 2026-12-09).** The discovery interview is done (see below). The knowledge architecture is **approved** (v1.1) in `07_DATABASE_AND_DATA_MODEL.md` §11.

The platform must include an integrated Second Brain and Knowledge Management Engine. It is a **foundational system capability**, not a standalone application or an optional notes module. It runs across JA WAR ROOM HQ, NAMETBC HQ and NAMETBC CLIENT PORTAL while keeping strict information boundaries and permissions.

## Core capabilities (confirmed)
- Universal capture of notes, ideas, links, documents, references and other information.
- A searchable, structured knowledge library.
- AI-powered semantic search and contextual retrieval.
- Connected knowledge linking people, projects, clients, decisions, documents and ideas.
- Historical context and decision tracking.
- AI summarisation, synthesis and pattern recognition.
- Contextual recommendations and proactive surfacing of relevant information.
- Turning captured information into tasks, projects, reminders or knowledge records, **only when explicitly instructed**.
- Source attribution, so users can see where retrieved information came from.

## Knowledge domains (confirmed)
| Domain | Lives in | Contents |
|---|---|---|
| **Personal Brain** | JA WAR ROOM HQ | Private personal knowledge, ideas, goals, interests, preferences, research, life admin. |
| **Business Brain** | NAMETBC HQ | Agency strategy, SOPs, service knowledge, operational processes, team knowledge, internal decisions, creative direction, business intelligence. |
| **Client Knowledge** | Agency workspace, scoped per `client_id`. Shown in the Client Portal later. | Strictly isolated client-specific information: brand guidelines, approved references, client preferences, project history, approved learnings. |

## AI memory and retrieval (confirmed)
- The central orchestrator retrieves only from the domain(s) allowed by the user's permissions **and** the current active workspace. This reuses the active-workspace safeguard in `07_DATABASE_AND_DATA_MODEL.md` §2.
- Knowledge never moves automatically between personal, business and client domains. Any cross-domain sharing must be explicitly permitted and audited.
- Every knowledge item carries an epistemic status: **verified**, **user decision**, **AI-generated suggestion** or **unverified assumption**.
- Historical knowledge is never silently overwritten. Version history and decision records are kept.

## Knowledge architecture (required properties)
Structured database records, document indexing, semantic search, metadata, relationships, version history and source references. It must scale as knowledge accumulates without compromising privacy, accuracy or user control.

## How this fits existing decisions
- **Replaces** the separate "notes & knowledge" (personal) and "knowledge base" (agency) modules. Both become views of the Second Brain.
- **The client portal still has no AI assistant.** Client contacts would see only agency-approved client knowledge, as a read-only library, once the portal is built. Only internal users' AI retrieves client knowledge.
- **Proposed technical approach** (to be confirmed after the interview):
  - Postgres `pgvector` inside Supabase, so semantic-search vectors sit under the same Row-Level Security as everything else.
  - An embeddings provider is required. The Claude API doesn't provide embeddings, so this is an extra provider and cost decision.

## Discovery answers (confirmed 2026-12-09)
| Topic | Decision |
|---|---|
| **Capture** | Quick capture in the OS (command bar / orb); forwarding emails to a private capture address; saving links from browser and phone. *(No voice notes for now.)* |
| **Organising** | AI suggests tags, links and where each item belongs; **you confirm**. |
| **Surfacing** | Related knowledge appears in context and in the morning/evening briefings. No push notifications. |
| **Imports at launch** | Apple Notes (via export files), Google Docs/Drive, Dropbox documents. |
| **AI privacy** | All domains may be processed through API providers on no-training terms. Domains are never mixed. |
| **Embeddings provider** | Decide at build time after comparing cost and quality. |
| **AI-generated knowledge** | **Saved only if you approve it.** Until then it waits in a suggestions queue. |
| **Business Brain visibility** | All internal users by default; any item can be restricted to founders or a department. |
| **Maintenance** | A weekly review digest lists stale, conflicting or unverified items to confirm, update or archive. |

Architecture: see `07_DATABASE_AND_DATA_MODEL.md` §11 (approved v1.1).
