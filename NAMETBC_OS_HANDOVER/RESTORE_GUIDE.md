# Restore / Continue Guide

1. Unzip this package into the project workspace.
2. Give Claude `MASTER_PROMPT.md` and ask it to read the entire package before making changes.
3. Provide the current application source repository separately.
4. If restoring an existing deployment, restore its database from a verified backup.
5. Reconnect Google Workspace, Dropbox, Google Drive and social platforms through secure OAuth/secret management flows.
6. Do not paste secrets into JSON, Markdown or chat.
7. Ask Claude to compare the actual repository and deployment state with `config/PROJECT_STATE.json`.
8. Update project state and changelog only after verifying the current state.

This package does not contain source code, production data, credentials or copies of Dropbox/Google Drive assets.
