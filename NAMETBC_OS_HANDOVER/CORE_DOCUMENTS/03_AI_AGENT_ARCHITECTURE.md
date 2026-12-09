# AI Agent Architecture and Behaviour

## Confirmed
- Central AI orchestrator coordinates specialist agents.
- Natural-language commands can result in authorised execution.
- Agents may communicate within strict permissions.
- Business AI: strategic, analytical, execution-focused.
- Personal AI: conversational, proactive, familiar.
- Client portal has no AI assistant.
- Sensitive actions require approval.
- Personal information and client data must remain within authorised boundaries.

## Agent line-up (confirmed 2026-12-09)
**NAMETBC HQ:** a business orchestrator (name TBD) with 6 specialists:
| Agent | Does | Who can use it |
|---|---|---|
| Operations | Workload, capacity, SOP adherence, stuck/overdue work, in-app nudges | All internal users |
| Project Management | Projects, tasks and deadlines, **only as directed** | All internal users |
| Production | Content pipeline (brief → published), shoot dates, post-production, captions/copy drafts | All internal users |
| Client Services | Client status, Client Knowledge, client message drafts, report assembly | All internal users |
| Growth & Marketing | Analytics, paid media, performance insights and report sections | All internal users (cross-client comparisons: founders only) |
| Finance | Invoices, revenue/costs, finance snapshot, headline totals | **Founders only** |

**JA WAR ROOM HQ:** a single chief of staff (name TBD), with no specialists. It does the morning brief and evening wrap, organises, reminds and researches, and handles the Personal Brain. It can read shared agency items, but no other agency data.

Full definitions are in `../config/AGENT_REGISTRY.json`. Per-agent tool lists are proposed defaults, reviewed when each module is built.

## Autonomy and approvals (confirmed)
- **Internal, reversible actions** (task status, internal notes, filing a confirmed Second Brain item): done when the user explicitly instructs it, logged, with undo.
- **Sensitive actions** always go to the approval queue: external comms, publishing/scheduling, report release, client-visible changes, deletions, permission changes.
- **Approvers:** founders; leads for their own departments' clients. Finance, permissions and deletions: founders only.
- **Nudges:** in-app to assignees, with a summary to the owner. No external nudges.
- AI-generated knowledge is saved only after approval (see `11_SECOND_BRAIN_AND_KNOWLEDGE.md`).

## Models and budget (confirmed)
- **Tiered by task, with Opus as the ceiling:**
  - Haiku: tagging, filing, nudges.
  - Sonnet: chat, summaries, drafts, briefings.
  - Opus: client reports, strategy, synthesis.
- **AI budget:** about $20/month (Claude API + embeddings).
- **Provisional cap behaviour (configurable):** alerts at 50% and 80%. At 100%, automatic jobs pause and chat moves to the small tier until the owner raises the cap.

## Required controls
- Tool-level authorisation and least privilege
- Requesting user's permission ceiling
- Explicit data scopes
- Agent-to-agent delegation controls
- Approval queue
- Audit trail
- Safe failure and rollback behaviour where possible

Registry line-up approved 2026-12-09. Review each agent's tool allowlist with the user when its module is built.
