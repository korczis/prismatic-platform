# Multiuser Coordination — Koordinace více uživatelů (Multiuser Coordination Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika definuje, jak Prismatic Platform koordinuje práci více uživatelů paralelně na sdílených zdrojích — DD případech, M&A dealech, OSINT vyšetřováních, Academy lekcích. Bez koordinace by docházelo ke konfliktům: dva analytici editují stejný report, jeden přepíše práci druhého; nebo dva agenti vykonávají operace na stejném entity bez vědomí o sobě.

V praxi koordinace běží přes Phoenix PubSub a Phoenix Presence — když uživatel otevře LiveView page, platforma zaregistruje jeho session do presence registry s metadaty (kdo, kdy začal, jaké zdroje editue). Ostatní uživatelé pracující na stejných zdrojích vidí presence indicator a typing notifications. Při uložení změny pubsub broadcastuje event všem subscribed clients, kteří refreshnou svůj view.

Konfliktní scenarios: optimistic locking pro tabulkové edity (verze v Ecto schema kontroluje, jestli mezitím někdo nezměnil stejný řádek), edit locking pro long-running transactions (DD report generation lockne case na dobu kompilace), append-only logy pro auditní stopu (kdo co kdy změnil, viz REAL pillar). Žádné silent overwrites — vždy explicit user resolution.

Politika také pokrývá agent-to-agent coordination — pokud dva agenti pracují na stejném tasku přes /coordinate, platforma alokuje work tree paralelně přes git worktrees a merguje výsledky. Pre-commit hook validuje, že žádný komponent nemá race condition v shared state mutation. CI pipeline má integration tests proti concurrent access patterns.

## Original English specification

## Policy Specification

```yaml
policy-spec:
  id: multiuser-coordination
  name: Multiuser Coordination Policy
  version: "1.0.0"
  enforcement: mandatory
  authority: SUPREME_COMMAND
  mycelial_sync: true
  blackboard_integration: true
```

## Purpose

Ensures safe parallel operation of multiple AI assistant instances through
mandatory session coordination, lock management, and conflict resolution.

## Mandatory Requirements

### 1. Session Registration (REQUIRED)
All sessions MUST register in `.aiad/sync/current-session.yaml` before writes.

### 2. Lock Acquisition (REQUIRED)
All context saves MUST acquire lock via MCP Blackboard coordination.

### 3. Heartbeat (REQUIRED)
Active sessions MUST maintain heartbeat via mycelial network.

### 4. Context Preservation (REQUIRED)
All sessions MUST save context before termination.

### 5. Conflict Resolution (REQUIRED)
Conflicts MUST be resolved via coordinate-or-wait strategy.

## Mycelial Network Patterns

```elixir
# Session state propagation
Prismatic.Mycelial.propagate(:session_state, %{
  session_id: session_id,
  provider: provider,
  status: status
})

# Conflict detection
Prismatic.Mycelial.detect_emergence(:session_conflict, sessions)

# Network healing on conflict
Prismatic.Mycelial.heal(:session_coordination)
```

## MCP Blackboard Integration

```elixir
# Register session in blackboard
Prismatic.MCP.Blackboard.put("sessions:#{session_id}", %{
  provider: provider,
  started_at: DateTime.utc_now(),
  status: :active
})

# Acquire lock
Prismatic.MCP.Blackboard.acquire_lock("context:write", session_id)

# Release lock
Prismatic.MCP.Blackboard.release_lock("context:write", session_id)
```

## Enforcement Actions

| Violation | Action | Severity |
|-----------|--------|----------|
| Unregistered session | Block write | CRITICAL |
| Missing lock | Block save | CRITICAL |
| Missed heartbeat | Mark stale | WARNING |
| Conflict detected | Coordinate | HIGH |

## Quality Gates

- Pre-commit: Validate session state
- CI/CD: Verify no orphan locks
- Merge: Ensure clean session history

---

*Authority: SUPREME_COMMAND*
*Enforcement: MANDATORY*
*Created: 2025-12-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
