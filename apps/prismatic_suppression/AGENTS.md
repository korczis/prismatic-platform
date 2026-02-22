# Prismatic Suppression - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Epistemic Suppression Detection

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

This document specifies agent deployment patterns for **prismatic_suppression**, the research-only epistemic suppression detection engine analyzing how alternative interpretations and bifurcations can be suppressed. The forgetting mechanism is intentionally absent. Research context required for all operations.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Suppression Coordinator
       |
  +----+----+----+
  |    |    |    |
Detect  Model  Plural. Ethics
Engine  Engine Analyze Monitor
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical detection failures | `/archer-supreme` |
| **Suppression Coordinator** | DOMAIN | Suppression detection strategy | `/orchestrate` |
| **Gray Edge Finder** | TACTICAL | Boundary value detection | `/color-team status` |
| **Blue Signal Aggregator** | TACTICAL | Suppression signal correlation | `/blue-team posture` |

---

## Deployment Patterns

### Pattern 1: Suppression Detection

Deploy the suppression coordinator for detecting 8 suppression types (visibility reduction, alternative hiding, narrative monopoly, bifurcation erasure, plurality collapse, normalization pressure, Overton manipulation, consensus manufacturing).

### Pattern 2: Plurality Health Analysis

Use the plurality analyzer pattern for assessing epistemic diversity, monopoly risk, and plurality trends with recommendations for maintaining healthy epistemic ecosystems.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Detection coordination | Multi-type suppression analysis |
| `code` | Detector implementation | New suppression type detection |
| `test` | Detection validation | Pattern accuracy and ethics tests |
| `review` | Ethics review | Research-only mode enforcement |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Evil](../prismatic_evil/CLAUDE.md) - Adversarial epistemic patterns
- [Prismatic Deduction](../prismatic_deduction/CLAUDE.md) - Logical reasoning analysis

---

*Prismatic Suppression Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
