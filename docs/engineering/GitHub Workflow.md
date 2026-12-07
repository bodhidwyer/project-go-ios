---
type: engineering
updated: 2026-12-07
---

# GitHub workflow

- Repo: `stilllydev/project-go-ios`, private.
- `main` holds integrated, verified work. Feature branches are short-lived (`feature/steps-history`, `fix/bottle-clip`). One agent per branch; parallel agents use worktrees.
- Pull requests for anything substantial, opened as drafts, with the CI run linked.
- Never force-push a shared branch. Never commit secrets, signing material, real health data or `.env` files (`.gitignore` covers the usual suspects).
- CI: [[Remote Mac Setup]].
