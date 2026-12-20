---
type: engineering
updated: 2026-12-07
---

# Agent operating model

The lead session owns architecture, integration and the final quality gate. Specialists get one narrow task, a list of files they may touch, and a handoff note in `agent-logs/` when they finish.

Project-local agent definitions live in `.claude/agents/`:

| Agent | Owns | May edit |
|---|---|---|
| design-critic | Screenshot review against [[design-system]] and the anti-slop rules | `docs/design/` only |
| healthkit-reviewer | HealthKit correctness, privacy, date boundaries | Reviews; edits `Sources/ProjectGo/Data/HealthKit/` only when asked |
| qa-engineer | Test plans, accessibility audits, regression checks | `Tests/`, `docs/testing/` |
| knowledge-curator | Vault links, frontmatter, dashboards, handoffs | `docs/` |

Rules: no two agents edit the same file at once; shared files (`project.yml`, tokens, domain models) are changed only by the lead.

## Codex

OpenAI Codex can work on this repo too. It reads `AGENTS.md` (same rules as `CLAUDE.md`) and `.codex/config.toml`, which sets the model to `gpt-6.3-astra` with on-request approvals and a workspace-only sandbox. Codex follows the same branch, PR and handoff rules as every other agent. Don't let Codex and Claude edit the same branch at the same time.
