# AI Metacognitive - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: Metacognitive Analysis and Bias Detection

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

This document specifies agent deployment patterns for **ai_metacognitive**, the metacognitive analysis engine providing second-order reasoning analysis, 8-bias detection, uncertainty quantification, self-modeling, and NABLA axiom compliance.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Metacognitive Coordinator
       |
  +----+----+----+
  |    |    |    |
Bias   Uncert. Self  Reasoning
Detect Quant.  Model Validator
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical reasoning failures | `/archer-supreme` |
| **Metacognitive Coordinator** | DOMAIN | Reasoning analysis strategy | `/orchestrate` |
| **Purple Closure Analyst** | TACTICAL | Bias detection loop closure | `/purple-team closure` |
| **White Invariant Prover** | TACTICAL | Reasoning validation proofs | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Reasoning Analysis Pipeline

Deploy the metacognitive coordinator for comprehensive reasoning analysis combining bias detection (8 Bandura types), uncertainty quantification (epistemic/aleatoric), and self-model construction from trace histories.

### Pattern 2: NABLA Axiom Enforcement

Use the axiom enforcer pattern to validate all metacognitive operations against 7 NABLA axioms, ensuring epistemic integrity of reasoning analyses.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Analysis pipeline coordination | Multi-step reasoning analysis |
| `code` | Bias detector implementation | New cognitive bias detection |
| `test` | Bias validation testing | Detection accuracy verification |
| `review` | Reasoning coherence review | Analysis quality gates |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Safety](../ai_safety/CLAUDE.md) - Pre-decision reasoning validation
- [AI Interpretability](../ai_interpretability/CLAUDE.md) - Explanation coherence

---

*AI Metacognitive Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
