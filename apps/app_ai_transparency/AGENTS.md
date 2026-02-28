# AI Transparency - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: Transparency, Provenance, and Decision Audit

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

This document specifies agent deployment patterns for **ai_transparency**, the transparency and accountability engine providing data provenance tracking, immutable decision audit trails, transparency reporting, and metric computation.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Transparency Coordinator
       |
  +----+----+----+
  |    |    |    |
Proven. Audit  Report Metric
Track   Trail  Gen.   Comp.
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical audit failures | `/archer-supreme` |
| **Transparency Coordinator** | DOMAIN | Audit and provenance strategy | `/orchestrate` |
| **Audit Expert** | TACTICAL | Decision trail design | `/code` |
| **White Contract Validator** | TACTICAL | Provenance chain verification | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Provenance Pipeline

Deploy the transparency coordinator for end-to-end data provenance tracking including source registration, transformation logging, and lineage chain maintenance.

### Pattern 2: Decision Audit Trail

Use the audit expert for immutable decision logging with system ID, action, reasoning, inputs, outputs, and confidence levels across all AI alignment subsystems.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Cross-app audit coordination | Provenance across all AI apps |
| `code` | Audit module implementation | New provenance and reporting features |
| `test` | Audit integrity testing | Immutability and completeness verification |
| `review` | Compliance review | Transparency metric validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Safety](../ai_safety/CLAUDE.md) - Safety decision auditing
- [AI Interpretability](../ai_interpretability/CLAUDE.md) - Explanation provenance

---

*AI Transparency Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
