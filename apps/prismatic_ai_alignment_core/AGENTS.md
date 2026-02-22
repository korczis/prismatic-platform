# AI Alignment Core - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: AI Alignment Trait Architecture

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

This document specifies agent deployment patterns for **ai_alignment_core**, the foundational trait-based architecture for AI alignment operations providing 12 traits, 8 protocols, 6 behaviors, and compile-time adapter verification.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Alignment Coordinator
       |
  +----+----+----+
  |    |    |    |
Trait  Safety Value Protocol
Arch.  Guard  Eng.  Verifier
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical alignment failures | `/archer-supreme` |
| **Alignment Coordinator** | DOMAIN | Trait system design and integration | `/orchestrate` |
| **Elixir Architect** | TACTICAL | OTP supervision and behavior design | `/code` |
| **White Verifier** | TACTICAL | Formal trait contract verification | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Trait System Extension

When adding new alignment traits or extending the adapter framework, use the orchestrator to coordinate across all dependent AI apps (ai_safety, ai_value_align, ai_interpretability, ai_transparency, ai_metacognitive).

### Pattern 2: Contract Verification

Use the white verifier agent for formal verification of trait implementations and adapter compliance across the 12-trait system.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-app trait coordination | Trait propagation across 6 consumer apps |
| `code` | Adapter implementation | New trait and behavior code generation |
| `test` | Contract test generation | Automated compliance testing |
| `review` | Trait design review | Quality gates for trait changes |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Safety](../ai_safety/CLAUDE.md) - SafetyCheckable consumer
- [AI Value Align](../ai_value_align/CLAUDE.md) - ValueAssessable consumer

---

*AI Alignment Core Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
