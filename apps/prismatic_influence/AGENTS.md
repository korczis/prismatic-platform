# Prismatic Influence - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Influence Measurement and Manipulation Detection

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

This document specifies agent deployment patterns for **prismatic_influence**, the influence measurement and detection module providing discourse shift detection, communication effectiveness analysis, behavioral change tracking, and manipulation auditing. Analysis and detection only -- no optimization feedback.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Influence Coordinator
       |
  +----+----+----+
  |    |    |    |
Influ. Discou. Behav. Manip.
Meter  Shift   Track  Audit
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical detection failures | `/archer-supreme` |
| **Influence Coordinator** | DOMAIN | Influence analysis strategy | `/orchestrate` |
| **OSINT Analyst** | TACTICAL | Influence source investigation | `/investigate` |
| **Blue Signal Aggregator** | TACTICAL | Cross-domain signal correlation | `/blue-team posture` |

---

## Deployment Patterns

### Pattern 1: Influence Measurement

Deploy the influence coordinator for quantifying influence across dimensions (reach, engagement, penetration depth, temporal persistence) with ethics enforcement validation on all operations.

### Pattern 2: Manipulation Auditing

Use the manipulation audit pattern to detect covert influence operations, Overton window shifts, and narrative dominance changes with full audit trails.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-domain coordination | Influence + narrative + embodiment analysis |
| `investigate` | Source research | Influence actor identification |
| `code` | Detector implementation | New discourse shift detection |
| `review` | Ethics review | No-optimization-feedback enforcement |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Narrative](../prismatic_narrative/CLAUDE.md) - Narrative composition
- [Prismatic Embodiment](../prismatic_embodiment/CLAUDE.md) - Community intelligence

---

*Prismatic Influence Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
