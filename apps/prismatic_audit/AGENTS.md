# Prismatic Audit - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Compliance

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem overview |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Agent Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All 393 agents with specifications |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | 202 slash commands |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

This document specifies agent deployment patterns for **prismatic_audit**, the Ecto change tracking and versioning system.

---

## Agent Ecosystem

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Compliance Coordinator** | DOMAIN | Audit decisions | `/audit` |
| **Ecto Expert** | TACTICAL | Implementation | `/code` |
| **QA Testing** | TACTICAL | Audit testing | `/test` |

---

## Deployment Patterns

### Pattern 1: Audit Integration

```bash
# Step 1: Design
/orchestrate "design audit integration for new schema"

# Step 2: Implementation
/code "integrate audit tracking"

# Step 3: Testing
/test "test audit trail creation"

# Step 4: Validation
/audit "validate audit compliance"
```

### Pattern 2: Version Query

```bash
# Step 1: Query design
/code "implement version history query"

# Step 2: Performance
/optimize "optimize version queries"

# Step 3: Testing
/test "test query performance"
```

---

## Quality Enforcement

```yaml
constraints:
  - policy: audit-immutability
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Compliance Coordinator
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
