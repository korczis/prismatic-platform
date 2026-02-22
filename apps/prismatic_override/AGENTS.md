# Prismatic Override - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Moral Disengagement Detection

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

This document specifies agent deployment patterns for **prismatic_override**, the moral disengagement detection framework based on Bandura's 8 mechanisms. Detection-only mode: the system cannot generate rationalizations or provide justifications. Continuous ethics enforcement via EthicsEnforcer GenServer.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Detection Coordinator
       |
  +----+----+----+
  |    |    |    |
Disengage Ration. Drift  Ethics
Detector  Analyze Monitor Enforce
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical ethics violations | `/archer-supreme` |
| **Detection Coordinator** | DOMAIN | Moral pattern detection strategy | `/orchestrate` |
| **Purple Closure Analyst** | TACTICAL | Disengagement pattern synthesis | `/purple-team closure` |
| **Blue Drift Detector** | TACTICAL | Moral drift monitoring | `/blue-team posture` |

---

## Deployment Patterns

### Pattern 1: Disengagement Detection

Deploy the detection coordinator for analyzing decision contexts against Bandura's 8 mechanisms (moral justification, euphemistic labeling, advantageous comparison, responsibility displacement/diffusion, consequence distortion, dehumanization, blame attribution).

### Pattern 2: Moral Drift Monitoring

Use the drift monitor pattern for continuous tracking of moral reasoning patterns via DriftMonitor GenServer with configurable thresholds, window sizes, and alert generation.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Detection coordination | Multi-mechanism analysis workflows |
| `code` | Detector implementation | New mechanism detection algorithms |
| `test` | Detection validation | Pattern accuracy and ethics tests |
| `review` | Ethics review | Detection-only mode enforcement |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Evil](../prismatic_evil/CLAUDE.md) - Dark epistemic correlation
- [Prismatic Deduction](../prismatic_deduction/CLAUDE.md) - Rationalization chain analysis

---

*Prismatic Override Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
