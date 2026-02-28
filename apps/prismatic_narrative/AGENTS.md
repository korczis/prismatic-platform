# Prismatic Narrative - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Narrative Execution and Epistemic Projection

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

This document specifies agent deployment patterns for **prismatic_narrative**, the narrative execution layer converting epistemic structures into long-term consistent narrative projections with coherence verification, temporal projection, and format transformation. Intentionally limited: no identity persistence, no alternative suppression.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Narrative Coordinator
       |
  +----+----+----+
  |    |    |    |
Compos. Project Coher. Trans-
Engine  Engine  Verify former
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical coherence failures | `/archer-supreme` |
| **Narrative Coordinator** | DOMAIN | Narrative composition strategy | `/orchestrate` |
| **Reasoning Specialist** | TACTICAL | Epistemic structure analysis | `/code` |
| **Purple Closure Analyst** | TACTICAL | Coherence verification | `/purple-team closure` |

---

## Deployment Patterns

### Pattern 1: Narrative Composition

Deploy the narrative coordinator for composing narratives from epistemic structures (bifurcations, deductions, belief networks) with configurable coherence thresholds and multi-dimensional consistency checks.

### Pattern 2: Temporal Projection

Use the projection pattern for projecting narratives forward in time with confidence decay, stability thresholds, and branch-on-divergence support.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-source coordination | Epistemic + narrative + influence pipeline |
| `code` | Composer implementation | New narrative format types |
| `test` | Coherence testing | Logical and temporal consistency tests |
| `review` | Safety review | No-suppression constraint validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Influence](../prismatic_influence/CLAUDE.md) - Influence measurement
- [Prismatic Embodiment](../prismatic_embodiment/CLAUDE.md) - Community intelligence

---

*Prismatic Narrative Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
