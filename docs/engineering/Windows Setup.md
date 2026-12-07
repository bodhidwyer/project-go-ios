---
type: engineering
status: draft
updated: 2026-12-07
---

# Windows setup

Nothing on this page has been verified on the owner's PC yet. Commands get marked verified once they've actually run there.

## What the PC needs

| Tool | Why | Install (official) |
|---|---|---|
| Git | Version control | `winget install --id Git.Git -e` |
| GitHub CLI | Repo, PRs, triggering CI | `winget install --id GitHub.cli -e`, then `gh auth login` (browser flow, never paste a token in chat) |
| Node.js LTS | Remotion product film (Milestone 8) | `winget install --id OpenJS.NodeJS.LTS -e` |
| Obsidian | Opening the `docs/` vault | `winget install --id Obsidian.Obsidian -e` or https://obsidian.md/download |
| Revyl CLI | Remote Mac sessions | Follow the current Windows instructions at https://docs.revyl.com/install.md |

Check what's already there in PowerShell:

```powershell
git --version; gh --version; node --version; npm --version; revyl --version
Get-ChildItem "$env:LOCALAPPDATA\Programs\Obsidian" -ErrorAction SilentlyContinue
```

## Getting the code

```powershell
gh repo clone stilllydev/project-go-ios
```

There's no Xcode on Windows, so the PC edits code, docs and the vault. Builds happen on GitHub Actions or a Revyl Mac (see [[Remote Mac Setup]]).
