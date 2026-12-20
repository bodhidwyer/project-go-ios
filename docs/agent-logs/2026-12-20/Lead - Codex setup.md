---
type: handoff
date: 2026-12-20
---

# Codex setup

Owner asked to bring in Codex with GPT-6.3 Astra.

- Added `AGENTS.md` at the root: the `CLAUDE.md` rules written for Codex, plus git and review guidance.
- Added `.codex/config.toml`: `model = "gpt-6.3-astra"`, high reasoning, `approval_policy = "on-request"`, `sandbox_mode = "workspace-write"`, `CLAUDE.md` as fallback project doc. No keys or personal settings in it; the repo is public.
- `CLAUDE.md` now points at both files and asks that rules stay in step.
- App code is untouched. In-app AI stays on Apple's on-device model.

Not run: Codex itself (needs the owner's ChatGPT sign-in). Codex only reads the project config once the folder is marked trusted.
