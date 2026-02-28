# Prismatic Core - Agent Deployment Guide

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

This document specifies agent deployment patterns for **prismatic_core**, the foundational shared library providing common functionality across all Prismatic applications.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Platform Architect
       |
  +----+----+----+
  |    |    |    |
Schema Behaviour Utils Types
Expert Expert   Expert Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Platform Architect** | DOMAIN | Core architecture | `/orchestrate` |
| **Elixir Architect** | TACTICAL | Implementation | `/code` |
| **QA Testing** | TACTICAL | Contract testing | `/test` |

---

## Deployment Patterns

### Pattern 1: New Shared Schema

```bash
# Step 1: Design
/orchestrate "design new shared schema for prismatic_core"

# Step 2: Implementation
/code "implement schema with changeset"

# Step 3: Testing
/test "create schema tests with property-based testing"

# Step 4: Update consumers
/orchestrate "update all apps using new schema"
```

### Pattern 2: New Behaviour

```bash
# Step 1: Design callbacks
/orchestrate "design behaviour callbacks"

# Step 2: Implementation
/code "implement behaviour with default implementations"

# Step 3: Contract tests
/test "create contract tests for behaviour"

# Step 4: Documentation
/chronic "document behaviour with implementation examples"
```

### Pattern 3: Utility Enhancement

```bash
# Step 1: Analysis
/investigate "analyze utility requirements"

# Step 2: Implementation
/code "implement utility function"

# Step 3: Testing
/test "test utility with edge cases"

# Step 4: Integration
/orchestrate "integrate utility across platform"
```

---

## Critical Considerations

### Impact Assessment

Changes to `prismatic_core` affect ALL umbrella applications:

1. **Schema changes** - May require migrations
2. **Behaviour changes** - May break implementations
3. **Type changes** - May cause dialyzer errors
4. **Utility changes** - May affect performance

### Testing Requirements

- 100% coverage on public API
- Property-based tests for complex logic
- Contract tests for all behaviours
- Integration tests across consumers

---

## Quality Enforcement

```yaml
constraints:
  - policy: elixir-best-practices
    enforcement: hard
  - policy: no-mercy-no-doubts
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
  - policy: backward-compatibility
    enforcement: soft
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Task Success Rate | 99%+ |
| Test Coverage | 90%+ |
| API Stability | High |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Platform Architect (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
