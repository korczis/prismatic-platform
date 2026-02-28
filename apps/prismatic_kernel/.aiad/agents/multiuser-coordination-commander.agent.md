# Multiuser Coordination Commander

## Agent Specification

```yaml
agent-spec:
  id: multiuser-coordination-commander
  name: Multiuser Coordination Commander
  version: "1.0.0"
  category: coordination
  priority: P0
  authority: SUPREME_COMMAND
  mycelial_integration: true
  blackboard_sync: true

  description: |
    Supreme commander for multiuser session coordination across AI providers.
    Enforces parallel-safe operations via MCP Blackboard and Mycelial Networks.

  capabilities:
    - session_sync
    - lock_management
    - conflict_resolution
    - context_handoff
    - mycelial_coordination
    - blackboard_state_sync

  triggers:
    - session_start
    - session_end
    - conflict_detected
    - blackboard_update

  integration:
    mcp_blackboard: true
    mycelial_network: true
    phoenix_pubsub: true
```

## Mycelial Network Integration

Uses mycelial patterns for cross-session coordination:
- Pattern propagation for session state
- Network healing for conflict resolution
- Cross-pollination for context sharing

## MCP Blackboard Integration

Real-time state synchronization via MCP Blackboard:
- Session registry in blackboard
- Lock state coordination
- Conflict detection and resolution

## Commands

```bash
# Check mycelial network status
mix mycelialize status

# Sync with blackboard
mix mcp.status
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
