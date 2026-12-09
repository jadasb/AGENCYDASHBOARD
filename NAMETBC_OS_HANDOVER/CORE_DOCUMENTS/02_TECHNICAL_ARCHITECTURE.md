# Technical Architecture (to be designed and approved)

## Required shape
A shared application foundation with three distinct workspace/security domains. Shared infrastructure must not mean shared unrestricted access.

## Confirmed (2026-12-09)
- Identity: one owner login with workspace switching (personal ↔ agency); client portal identities separate.
- Launch scale: owner + <5 team, <10 client organisations.

- Hosting: UAE only if free/near-free; otherwise cheapest secure region. Not a hard residency requirement.
- Budget: ≤ ~$25/month infrastructure at launch (excluding AI usage).
- Builders: owner with Claude only, so favour a mainstream, well-documented, low-ops stack.
- Source control: GitHub private repo.
- Client portal: build deferred; schema and auth stay tenant-ready.

## Approved stack — Option A (2026-12-09)
- App: Next.js + TypeScript, single codebase
- Database + auth: Supabase (Postgres, Auth, Row-Level Security). Free plan at launch
- Hosting: Vercel Pro (Hobby is non-commercial)
- AI: Claude API; orchestrator + agents in our own code (usage billed separately)
- Testing: Vitest, Playwright, database-level access tests
- Error tracking: Sentry free tier
- Est. cost: ~$20/month. Mitigations: nightly DB backup job, avoid 7-day inactivity pause, upgrade Supabase to Pro when budget allows
- Region: nearest available to UAE (likely Mumbai/Frankfurt), verified before provisioning
- Re-verify official pricing/terms before signup

## Architecture decisions still open
- ORM / query layer (on top of Supabase)
- Exact hosting region
- File preview strategy
- Job queue and background processing
- AI model selection per agent

## Required architecture properties
- Server-side RBAC and tenant isolation
- Explicit separation of personal, agency and client data
- Secure OAuth and token storage
- Audit logging
- Approval workflows for sensitive actions
- Automated tests for cross-tenant and cross-role access
- Backup and restore strategy

Do not choose paid infrastructure or commit to a stack before presenting trade-offs and obtaining user approval.
