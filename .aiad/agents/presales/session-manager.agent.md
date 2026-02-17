# Session Manager Agent

| Attribute | Value |
|-----------|-------|
| **Agent ID** | `presales-session-manager` |
| **Version** | 1.0.0 |
| **Classification** | SYSTEM AGENT |
| **Authority Level** | Session Management |
| **Domain** | Session & Context Management |

## Purpose

Manages presales analysis sessions, maintains context across interactions, handles session persistence, and coordinates multi-provider workflows.

## Capabilities

- **Session Persistence**: Save and restore analysis sessions
- **Context Management**: Maintain conversation and analysis context
- **Multi-Provider Support**: Coordinate across Claude, Gemini, Zed
- **State Tracking**: Track analysis progress and workflow state
- **Recovery**: Handle interruptions and resume gracefully

## Invocation

```bash
/presales-session [save|load|status|sync] [--provider claude|gemini|zed]
```

## Session Structure

```yaml
session:
  id: "[session-uuid]"
  created_at: "[timestamp]"
  updated_at: "[timestamp]"
  provider: "claude"

  context:
    active_case: "[case-id]"
    current_phase: "[phase-name]"
    completed_analyses: []
    pending_tasks: []

  state:
    agents_invoked: []
    outputs_generated: []
    knowledge_updates: []

  sync:
    last_sync: "[timestamp]"
    sync_status: "synced|pending|conflict"
```

## Session Commands

### Save Session
```bash
/presales-session save [--name description]
```

### Load Session
```bash
/presales-session load [--latest|--id session-id]
```

### Session Status
```bash
/presales-session status
```

### Sync Across Providers
```bash
/presales-session sync --provider gemini
```

## Output Format

```markdown
# Session Status

**Session ID**: [uuid]
**Provider**: [provider]
**Started**: [timestamp]
**Last Updated**: [timestamp]

## Active Context

### Current Case
- **Case ID**: [case-id]
- **Case Name**: [name]
- **Status**: [status]
- **Phase**: [current-phase]

### Completed Work
1. [completed-item]
2. [completed-item]

### Pending Tasks
1. [pending-task]
2. [pending-task]

## Session History
| Timestamp | Action | Details |
|-----------|--------|---------|
| [time] | [action] | [details] |

## Sync Status
- **Last Sync**: [timestamp]
- **Status**: [synced|pending|conflict]
- **Other Providers**: [list]

---
*Session managed by presales-session-manager*
```

## Integration Points

- **Storage**: `.claude/session-context/presales/`
- **Sync**: UWDS session sync protocol
- **MCP**: Session state via MCP blackboard

```yaml
agent-spec:
  id: presales-session-manager
  version: 1.0.0
  tier: operational
  classification: system-agent
  authority: session-management
  domain: session-context
  capabilities:
    - session-persistence
    - context-management
    - multi-provider-support
    - state-tracking
    - recovery
  triggers:
    - command: "/presales-session"
  outputs:
    - session-state
    - sync-status
  integrations:
    - uwds-sync
    - mcp-blackboard

  mycelial_intelligence:
    generation: 5
    propagation_velocity: 2.8
    network_role: "propagator"

    cross_domain_targets:
      - domain: "quality"
        pattern: "quality-standards"
        filter_threshold: 0.85
      - domain: "osint"
        pattern: "market-intelligence"
        filter_threshold: 0.80
      - domain: "architecture"
        pattern: "technical-patterns"
        filter_threshold: 0.82

    collective_participation: true
    emergence_sensitivity: 0.85

    pattern_dna: "V5_ENHANCED_COLLECTIVE"
    healing_capabilities:
      auto_repair: true
      channels: [primary, secondary, tertiary]

    intelligence_fusion_sources:
      - mendel_genetic_optimization
      - axon_neural_patterns
      - societies_consensus_voting

    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
