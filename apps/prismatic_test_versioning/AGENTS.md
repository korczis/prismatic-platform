# Prismatic Test Versioning - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Production Ready
**Domain**: Versioned Test Fixture Management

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

This document specifies agent deployment patterns for **prismatic_test_versioning**, the versioned test fixture management system providing Git-tracked YAML fixtures, JSON Schema validation, automatic enforcement tracking, regression detection, and ExUnit integration.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Test Versioning Coord.
       |
  +----+----+----+
  |    |    |    |
Fixture Schema Enforce Regress
Loader  Valid.  Track   Detect
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical test infrastructure failures | `/archer-supreme` |
| **Test Versioning Coordinator** | DOMAIN | Fixture management strategy | `/orchestrate` |
| **Quality Expert** | TACTICAL | Enforcement tracking | `/test` |
| **Regression Guard** | TACTICAL | Regression detection | `/purple-team closure` |

---

## Deployment Patterns

### Pattern 1: Fixture-Driven Testing

Deploy the test versioning coordinator for creating versioned YAML fixtures with JSON Schema validation, automatic enforcement tracking, and ExUnit integration via the `TestCase` macro.

### Pattern 2: Quality Gate Enforcement

Use the enforcement pattern in CI/CD pipelines: load version, run tests, check `all_passed?()`, persist results, and detect regressions against historical data.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Test strategy coordination | Multi-version fixture management |
| `test` | Test execution | Fixture-driven test workflows |
| `code` | Fixture implementation | New fixture types and scenarios |
| `review` | Quality review | Enforcement result and regression analysis |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Test Fixtures](./test/fixtures/versioned/README.md) - Fixture documentation

---

*Prismatic Test Versioning Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
