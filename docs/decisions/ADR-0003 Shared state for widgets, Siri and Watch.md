---
type: decision
status: accepted
date: 2026-12-08
tags: [architecture]
---

# ADR-0003: Shared state for widgets, Siri and Watch

## Context

Widgets, App Intents and the Watch run outside the app's process. They need today's numbers and goals, and two of them (the water widget button and Siri) need to log water.

## Decision

- The app writes a small `WidgetSnapshot` (JSON) to the app group whenever its numbers change. Readers roll it forward to today before trusting it, so yesterday's totals never show as today's.
- Widgets read steps live from HealthKit when the phone allows it, and fall back to the snapshot.
- Water logged outside the app goes into a pending queue in the app group. The app drains it on activation through the normal store, so there is one write path to the saved water log and Health.
- The Watch reads and writes its own copy of Apple Health. The iPhone imports Watch water like any other app's. Only goals, units and theme travel over WatchConnectivity.

## Consequences

- Water logged from a widget reaches Health when the app next opens, not instantly. Acceptable for now; noted in [[Known Issues]].
- No shared database between processes, which avoids migration and locking trouble. (SwiftData was replaced by JSON files in [[ADR-0006 A Swift package for xtool]].)
