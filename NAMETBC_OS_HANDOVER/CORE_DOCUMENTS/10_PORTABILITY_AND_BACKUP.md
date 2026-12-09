# Portability, Continuity and Backup

This handover package preserves product requirements and configuration. It is not a complete backup of the working application.

Maintain separate backups for:
- Application source code in a private version-control repository
- Database backups, encrypted and tested for restoration
- Environment configuration templates (never actual secrets)
- User-owned assets in Dropbox/Google Drive and their permission structure
- Deployment and infrastructure configuration

Never commit `.env`, tokens, passwords, OAuth secrets, private keys or production credentials. Use a secrets manager or secure environment variables.

When moving to a new Claude account or computer:
1. Provide this handover package.
2. Provide the current source repository.
3. Restore the database from a verified backup if needed.
4. Reconnect integrations securely; do not copy tokens into the JSON package.
5. Ask Claude to read all files and reconcile the current repo against `PROJECT_STATE.json`.
6. Update project state and changelog after verification.
