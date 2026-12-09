# Security and Permissions

## Non-negotiable boundaries
1. Personal workspace data is owner-only.
2. Agency data is available only to authorised internal users.
3. Client portal data is tenant-isolated.
4. A client can never access another client's data, including by changing URLs, IDs or API parameters.
5. Client-visible content and reports require explicit agency-controlled visibility.
6. AI agents cannot exceed the requesting user's permissions.
7. Cross-environment sharing is explicit, field-scoped and audited.

## Required controls
- Server-side RBAC and tenant enforcement
- Secure sessions and logout
- Least privilege for integrations
- Secrets manager / encrypted token storage
- Audit logs
- Approval gates for sensitive actions
- Tests for IDOR, cross-tenant access, privilege escalation and accidental disclosure
- Backup and restore tests

## Roles (confirmed 2026-12-09)
- **Founder:** full agency access incl. finance, settings and permissions.
- **Department lead:** their department's clients and projects.
- **Member:** only records assigned to them.
- Agency finance is founders-only.

## Agency → personal sharing (confirmed)
One-way, opt-in, audited. Allowed: the owner's assigned tasks/deadlines, agency calendar events the owner attends, headline financial totals (no client-level detail).

## Retention (confirmed)
Soft-deleted records recoverable for 30 days; audit log kept 12 months.

Two-factor authentication is not required for the initial release.
