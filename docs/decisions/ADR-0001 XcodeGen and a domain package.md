---
type: decision
status: accepted
date: 2026-12-07
tags: [architecture]
---

# ADR-0001: XcodeGen and a domain package

**Context.** Code is written on Windows and in cloud sessions with no Xcode, then built on a remote Mac or CI. Hand-editing `project.pbxproj` without Xcode is error-prone, and parallel branches that add files conflict there constantly. We also need the core rules (streaks, totals, plans) tested without a simulator.

**Options.** (1) Commit an Xcode project and edit it by hand. (2) Tuist. (3) XcodeGen with a local Swift package for domain logic.

**Decision.** XcodeGen (`project.yml`) generates the project on the Mac; the `.xcodeproj` is ignored by Git. Rules live in `Packages/ProjectGoKit`, Foundation only.

**Why.** XcodeGen is one YAML file, installs with Homebrew, and doesn't need its own runtime in the repo. Tuist is more capable but heavier than this project needs. The package runs `swift test` in seconds on any Mac.

**Consequences.** Anyone building locally runs `xcodegen generate` first. Widgets and Watch targets get added in `project.yml`. Domain code can't import SwiftUI or HealthKit, which is the point.
