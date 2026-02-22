# Prismatic Deduction - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Production
**Domain**: Deterministic Rule-Based Logical Reasoning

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

This document specifies agent deployment patterns for **prismatic_deduction**, the deterministic pure-functional rule engine implementing subject-predicate-object claim graphs with typed relations, confidence levels, modal logic, and R1-R4 rules for contradiction detection and knowledge gap analysis.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Reasoning Commander
       |
  +----+----+----+
  |    |    |    |
Claim  Rule  Lean4  NABLA
Graph  Engine Bridge Bridge
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical reasoning failures | `/archer-supreme` |
| **Reasoning Specialist** | DOMAIN | Claim graph analysis | `/orchestrate` |
| **Verification Commander** | TACTICAL | Lean4 proof generation | `/lean` |
| **White Invariant Prover** | TACTICAL | Formal property verification | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Claim Graph Analysis

Deploy the reasoning specialist for constructing claim graphs, adding typed relations (implies, contradicts, requires, supports), and executing R1-R4 rules with configurable thresholds.

### Pattern 2: Formal Verification

Use the Lean4 bridge pattern for generating formal proofs from deduction findings, exporting to Prolog knowledge base format, and validating through the NABLA epistemic framework.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-bridge coordination | DIL + Lean4 + NABLA + Blackboard |
| `lean` | Formal proofs | Theorem generation from findings |
| `code` | Rule implementation | New deduction rules (R5+) |
| `test` | Property-based testing | Claim graph invariant verification |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Lean4](../prismatic_lean4/CLAUDE.md) - Formal verification
- [Prismatic NABLA](../prismatic_nabla/CLAUDE.md) - Epistemic framework

---

*Prismatic Deduction Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
