# Prismatic Algorithms - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Production Ready
**Domain**: Pure Functional Decision Algorithms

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

This document specifies agent deployment patterns for **prismatic_algorithms**, the pure functional decision algorithm library providing SVD, PCA, calibration (Platt/isotonic), uncertainty quantification, sensitivity analysis, counterfactual generation, drift detection, and feature attribution.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Algorithm Coordinator
       |
  +----+----+----+
  |    |    |    |
Calib. Reduct. Uncert. Drift
Expert Expert  Expert  Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical algorithm failures | `/archer-supreme` |
| **Algorithm Coordinator** | DOMAIN | Algorithm selection and pipeline design | `/orchestrate` |
| **Elixir Architect** | TACTICAL | Nx/EXLA backend optimization | `/code` |
| **White Invariant Prover** | TACTICAL | Mathematical property verification | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Algorithm Development

Deploy the algorithm coordinator when implementing new pure functional algorithms. All functions must be deterministic, referentially transparent, and side-effect free with explicit RNG seed handling.

### Pattern 2: Performance Optimization

Use the EXLA backend pattern for JIT-compiled computation paths with the Nx framework, coordinating benchmark tests to verify no regression beyond 10%.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Algorithm pipeline design | Multi-step computation workflows |
| `code` | Algorithm implementation | Pure functional code generation |
| `test` | Property-based testing | Mathematical invariant verification |
| `review` | Numerical review | Precision and stability validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [ARCHITECTURE.md](./ARCHITECTURE.md) - System design principles

---

*Prismatic Algorithms Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
