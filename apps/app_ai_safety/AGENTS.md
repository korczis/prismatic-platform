# AI Safety - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: MVP Complete
**Domain**: Safety Verification and Constraint Enforcement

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

This document specifies agent deployment patterns for **ai_safety**, the safety verification engine providing real-time constraint evaluation, violation detection, emergency halt, automated remediation, and Trinity Gate validation.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
  Safety Coordinator
       |
  +----+----+----+
  |    |    |    |
Constr. Halt  Remed. Trinity
Guard   Exec  Engine Valid.
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical safety violations | `/archer-supreme` |
| **Safety Coordinator** | DOMAIN | Safety constraint design | `/orchestrate` |
| **Blue Auth Sentinel** | TACTICAL | Safety boundary monitoring | `/blue-team posture` |
| **White Contract Validator** | TACTICAL | Safety constraint proofs | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Safety Constraint Pipeline

Deploy the safety coordinator for comprehensive safety evaluation combining constraint registration, subject evaluation, violation detection, and automated remediation with Trinity Gate verification.

### Pattern 2: Emergency Halt Protocol

Use the emergency halt pattern for critical violations where immediate halting with immutable audit records and telemetry emission is required. Auto-halt triggers on critical severity + hard constraint violations.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-constraint coordination | Complex safety evaluation workflows |
| `code` | Constraint implementation | New safety constraint types |
| `test` | Safety property testing | Constraint violation edge cases |
| `review` | Safety audit review | Halt record and remediation validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - SafetyCheckable trait
- [AI Value Align](../ai_value_align/CLAUDE.md) - Value-informed thresholds

---

*AI Safety Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
