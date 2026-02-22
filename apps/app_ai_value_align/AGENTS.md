# AI Value Align - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: Value Alignment and Assessment

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem overview |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Agent Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All agents with specifications |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | Slash commands |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

This document specifies agent deployment patterns for **ai_value_align**, the value alignment engine providing multi-dimensional value system definition, weighted assessment, violation detection, system reconciliation, and mycelial knowledge propagation.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Value Alignment Coord.
       |
  +----+----+----+
  |    |    |    |
Value  Assess Violat. Recon-
System Engine Detect  ciler
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical value violations | `/archer-supreme` |
| **Value Alignment Coordinator** | DOMAIN | Value system design | `/orchestrate` |
| **Assessment Expert** | TACTICAL | Dimensional scoring | `/code` |
| **White Verifier** | TACTICAL | Value consistency proofs | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Value System Assessment

Deploy the value alignment coordinator for comprehensive subject assessment against multi-dimensional value systems with weighted scoring, tolerance checking, and violation detection.

### Pattern 2: System Reconciliation

Use the reconciliation pattern when merging multiple value systems via weighted average or priority strategies, coordinating with Trinity Gate for formal consistency validation.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-system coordination | Cross-domain value assessment |
| `code` | Dimension implementation | New value dimension types |
| `test` | Assessment validation | Score correctness and tolerance tests |
| `review` | Value system review | Dimension weight and threshold validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - ValueAssessable trait
- [AI Safety](../ai_safety/CLAUDE.md) - Safety-informed thresholds

---

*AI Value Align Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
