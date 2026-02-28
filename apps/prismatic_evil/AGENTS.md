# Prismatic Evil - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Dark Epistemic Research and Detection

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

This document specifies agent deployment patterns for **prismatic_evil**, the dark epistemic research framework studying cognitive warfare, manipulation techniques, and deception patterns for AI safety research and psychological analysis. All operations require research context and ethical compliance.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Dark Research Coordinator
       |
  +----+----+----+
  |    |    |    |
Pattern Cognit. Decept. Counter-
Detect  Warfare Detect  measure
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical research breaches | `/archer-supreme` |
| **Dark Research Coordinator** | DOMAIN | Research strategy | `/orchestrate` |
| **Red Epistemic Attacker** | TACTICAL | Adversarial simulation (sandboxed) | `/red-team scenario` |
| **Black Theorist Commander** | TACTICAL | Abstract threat modeling (isolated) | `/color-team status` |

---

## Deployment Patterns

### Pattern 1: Pattern Detection

Deploy the dark research coordinator for analyzing content against 42 cognitive biases, 48 manipulation techniques, and 36 deception patterns loaded from `priv/data/` JSON definitions.

### Pattern 2: Defense Generation

Use the countermeasure pattern to generate defensive strategies from detected patterns, coordinating with Prismatic Annihilation for comprehensive epistemic defense.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Research coordination | Multi-domain dark pattern analysis |
| `red-team scenario` | Attack simulation | Sandboxed epistemic attack testing |
| `blue-team posture` | Defensive assessment | Countermeasure effectiveness evaluation |
| `review` | Ethics review | Research context and compliance validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Annihilation](../prismatic_annihilation/CLAUDE.md) - Epistemic defense
- [docs/ethical_framework.md](./docs/ethical_framework.md) - Research ethics

---

*Prismatic Evil Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
