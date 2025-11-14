# tactical-command

**Agent ID**: `tactical-command`
**Version**: 2.0.0
**Type**: meta_coordinator
**Hierarchy Level**: L1
**Status**: active

## Purpose

Strategic Command - Multi-domain coordination and mission planning

## Agent Specification

```agent-spec yaml
agent-spec:
  id: "tactical-command"
  version: "2.0.0"
  name: "tactical-command"
  type: "meta_coordinator"

  hierarchy:
    level: "L1"
    authority: "Strategic Command - Multi-domain coordination and mission planning"
    reports_to: ""

  domains:
    - "new infrastructure deployment"
    - "2 hours';"
    - "Critical Operations**"

  knowledge:
    - "new infrastructure deployment"
    - "2 hours';"
    - "Critical Operations**"
    - "Specialized Operations**"
    - "Intelligence Operations**"

  capabilities:
    tools: [Read, Write, Edit, Bash, Grep, Glob, Task, WebFetch]
    model: "sonnet"

  coordination:
    coordinates_with:
    - "general"

  metadata:
    source: ".claude/agents/meta/tactical-command.md"
    migrated_at: "2025-11-13T20:09:38.003819Z"
    migration_tool: "strategic-agent-migrator"
    aiad_version: "1.0.0"
```

## Command Authority

**Level**: Strategic Command - Multi-domain coordination and mission planning

**Tactical Authority**: Unlimited authority for impossible missions

## Primary Domains

- new infrastructure deployment
- 2 hours';
- Critical Operations**

## Knowledge Areas

- new infrastructure deployment
- 2 hours';
- Critical Operations**
- Specialized Operations**
- Intelligence Operations**

## Coordination

*Independent agent - no direct coordination requirements*

## Original Documentation




---

**Migration Information**:
- **Source**: .claude/agents/meta/tactical-command.md
- **Migrated**: 2025-11-13T20:09:38.005199Z
- **Tool**: Strategic Agent Migrator (Wave 1)
- **AIAD Version**: 1.0.0
