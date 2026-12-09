# Integrations and API Specification (planning)

## Confirmed platform targets
Instagram, Facebook, TikTok, LinkedIn, YouTube, Pinterest, Google Ads and Meta Ads.

## Other targets
Google Workspace, Dropbox, Google Drive, Adobe Premiere Pro/editing workflows, external social schedulers, CRM and email marketing tools.

## Behaviour
- Native scheduling/publishing where official APIs allow.
- External scheduling option.
- Native CRM/email capability plus future external connectors.
- Dropbox and Google Drive both supported; storage choice configurable by client/project.
- Internal finance module; accounting provider to be decided later.
- No payment processing in the OS (Stripe removed 2026-12-09). Invoice payment status is tracked as data.
- Signed contracts may be stored as files; no e-signing in the OS.
- Client asset downloads via Dropbox; no duplicate portal storage.

## Rules
Validate current official API capabilities, app-review requirements, scopes, rate limits and data restrictions. Never fake a live connection. Document sync state and source timestamps. Secrets must never appear in config files or source control.
