# AI Drift - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: AI Drift Detection and Governance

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

This document specifies agent deployment patterns for **ai_drift**, the AI Drift Detection and Monitoring Platform providing statistical drift detection (KS, PSI, JS, Wasserstein, Anderson-Darling), multi-dimensional risk scoring, HRAiME governance framework, multi-tenant isolation, and role-based alert routing.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Drift Governance Coord.
       |
  +----+----+----+----+
  |    |    |    |    |
Detect Risk  Govern Alert Event
Engine Score  Frame  Route Process
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical drift incidents | `/archer-supreme` |
| **Drift Governance Coordinator** | DOMAIN | Drift monitoring and governance | `/orchestrate` |
| **Blue Drift Detector** | TACTICAL | Behavioral drift detection | `/blue-team posture` |
| **Purple Regression Guard** | TACTICAL | Drift regression monitoring | `/purple-team closure` |

---

## Deployment Patterns

### Pattern 1: Drift Detection Pipeline

Deploy the drift governance coordinator for the full detection pipeline: event ingestion, feature extraction, statistical testing (5 algorithms), baseline comparison, and risk scoring with severity classification.

### Pattern 2: Governance Workflow

Use the governance pattern for HRAiME-compliant drift processing: intent classification, risk accumulation with decay, timing-aware notifications, narrative generation, and role-based alert routing.

---

## Governance Commands

| Command | Purpose |
|---------|---------|
| `/orchestrate` | Full drift analysis workflow |
| `/blue-team posture` | Drift detection posture assessment |
| `/purple-team closure` | Governance loop closure |

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Full pipeline coordination | Detection + risk + governance workflow |
| `blue-team posture` | Drift detection | Statistical drift monitoring |
| `purple-team closure` | Governance closure | Alert routing and narrative validation |
| `code` | Algorithm implementation | New detection algorithms |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Drift Web](../ai_drift_web/CLAUDE.md) - LiveView dashboard
- [AI Evo Monitor](../ai_evo_monitor/CLAUDE.md) - Evolution tracking

---

*AI Drift Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
