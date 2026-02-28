# Prismatic API - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: In Development
**Domain**: Auto-Introspecting REST API Gateway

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

This document specifies agent deployment patterns for **prismatic_api**, the standalone Phoenix application that auto-discovers all `Prismatic*` facade modules via Elixir introspection and exposes them as a fully documented OpenAPI 3.0 REST API on port 4004.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 API Introspector
       |
  +----+----+----+
  |    |    |    |
Scanner Type   Dispatch OpenAPI
Engine  Mapper Control  Spec
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical API failures | `/archer-supreme` |
| **API Introspector** | DOMAIN | Discovery and dispatch design | `/prismatic-api` |
| **Elixir Architect** | TACTICAL | Scanner and registry design | `/code` |
| **White Contract Validator** | TACTICAL | OpenAPI spec validation | `/white-verify` |

---

## Deployment Patterns

### Pattern 1: Module Discovery

Deploy the API introspector for configuring module and function filter rules, ensuring new `Prismatic*` facades with `@spec` and `@doc` are automatically exposed through the generic dispatch controller.

### Pattern 2: Type Mapping

Use the type mapper pattern when extending Elixir `@spec` to OpenAPI JSON Schema conversion for complex custom types, union types, and struct definitions.

---

## API-Specific Commands

| Command | Purpose |
|---------|---------|
| `/prismatic-api status` | API health and registry stats |
| `/prismatic-api endpoints` | List all discovered endpoints |
| `/prismatic-api rescan` | Force registry rescan |
| `/prismatic-api spec` | Generate OpenAPI spec |

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Full API pipeline | Scanner + Registry + Dispatch coordination |
| `code` | Component implementation | Scanner, TypeMapper, Dispatcher |
| `test` | Contract testing | OpenAPI spec conformance |
| `review` | Security review | Auth, rate limiting, parameter validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AIAD Agent](../../.aiad/agents/prismatic-api-introspector.agent.md) - Agent definition
- [AIAD Command](../../.aiad/commands/prismatic-api.cmd.md) - Command definition

---

*Prismatic API Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
