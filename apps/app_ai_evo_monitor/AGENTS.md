# AI Evolution Monitor - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: AI Evolution Monitoring and Bifurcation Detection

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

This document specifies agent deployment patterns for **ai_evo_monitor**, the Evolution Monitoring Engine tracking AI system evolution, bifurcation detection (Hopf, saddle-node, pitchfork, transcritical), concept drift, versioned checkpointing, and automated rollback.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Evolution Coordinator
       |
  +----+----+----+
  |    |    |    |
Bifurc. Drift  Version Rollback
Detect  Detect Control Manager
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical evolution anomalies | `/archer-supreme` |
| **Evolution Coordinator** | DOMAIN | Evolution monitoring strategy | `/orchestrate` |
| **Blue Drift Detector** | TACTICAL | Behavioral drift detection | `/blue-team posture` |
| **Elixir Architect** | TACTICAL | ETS-backed subsystem design | `/code` |

---

## Deployment Patterns

### Pattern 1: Bifurcation Analysis

Deploy the evolution coordinator when investigating critical behavioral transitions in AI systems. Integrates with NABLA axiom enforcement for epistemic validation.

### Pattern 2: Automated Rollback

Use the rollback manager pattern for safety-critical scenarios where bifurcation or drift triggers automatic version restoration with audit trails.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-detector coordination | Bifurcation + drift combined analysis |
| `code` | Detector implementation | New detection algorithm development |
| `test` | Property-based testing | Statistical correctness verification |
| `review` | Algorithm review | Detection threshold validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system
- [AI Drift](../ai_drift/CLAUDE.md) - Drift detection platform

---

*AI Evolution Monitor Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
