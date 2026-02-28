# Prismatic Auth - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Infrastructure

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

This document specifies agent deployment patterns for **prismatic_auth**, the ACL/RBAC/ABAC authorization system.

---

## Agent Ecosystem

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Security critical | `/archer-supreme` |
| **Security Coordinator** | DOMAIN | Auth decisions | `/auth` |
| **Policy Expert** | TACTICAL | Policy implementation | `/code` |
| **QA Testing** | TACTICAL | Security testing | `/test` |

---

## Deployment Patterns

### Pattern 1: Policy Definition

```bash
# Step 1: Design policy
/orchestrate "design RBAC policy structure"

# Step 2: Implementation
/code "implement policy rules"

# Step 3: Testing
/test "test authorization scenarios"

# Step 4: Security review
/investigate "security review of policies"
```

### Pattern 2: Authorization Check

```bash
# Step 1: Design checks
/code "implement authorization checks"

# Step 2: Performance
/optimize "optimize authorization lookups"

# Step 3: Testing
/test "test authorization edge cases"
```

---

## Quality Enforcement

```yaml
constraints:
  - policy: security-first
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

**Authority**: Security Coordinator
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
