# Multiuser Coordination Policy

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
