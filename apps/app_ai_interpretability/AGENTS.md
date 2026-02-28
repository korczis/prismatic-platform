# AI Interpretability - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: Model Interpretability and Explainability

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

This document specifies agent deployment patterns for **ai_interpretability**, the model interpretability engine providing SHAP values, LIME explanations, feature importance ranking, decision path tracing, and counterfactual generation.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Interpretability Coord.
       |
  +----+----+----+
  |    |    |    |
SHAP   LIME  Feature Counter-
Engine Engine Import. factual
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical explanation failures | `/archer-supreme` |
| **Interpretability Coordinator** | DOMAIN | Explanation pipeline design | `/orchestrate` |
| **Algorithm Expert** | TACTICAL | SHAP/LIME implementation | `/code` |
| **White Verifier** | TACTICAL | Explanation correctness proofs | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Explanation Pipeline

Deploy the interpretability coordinator for end-to-end explanation workflows combining SHAP analysis, feature importance, and decision path tracing into comprehensive model explanations.

### Pattern 2: Counterfactual Analysis

Use the counterfactual generation pattern to identify minimal feature changes producing different outcomes, coordinating with the NABLA axiom enforcer for epistemic validity.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-method coordination | Combined SHAP + LIME analysis |
| `code` | Algorithm implementation | New explanation method development |
| `test` | Mathematical validation | Property tests for explanation correctness |
| `review` | Accuracy review | Explanation faithfulness checks |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system
- [AI Transparency](../ai_transparency/CLAUDE.md) - Audit trail for explanations

---

*AI Interpretability Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
