# Prismatic 3NL - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Intelligence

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

This document specifies the agent deployment patterns, coordination workflows, and collaboration strategies for development, maintenance, and evolution of the **prismatic_3nl** application.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Intelligence Coordinator
       |
  +----+----+
  |         |
NLP       Language
Specialist Specialist
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Intelligence Coordinator** | DOMAIN | Architecture decisions | `/investigate` |
| **Elixir Specialist** | TACTICAL | Implementation | `/code` |
| **QA Testing** | TACTICAL | Test generation | `/test` |

---

## Deployment Patterns

### Pattern 1: Feature Development

```bash
# Step 1: Architecture guidance
/orchestrate "design new NLP feature for prismatic_3nl"

# Step 2: Implementation
/code "implement intent classifier enhancement"

# Step 3: Testing
/test "generate tests for intent classifier"

# Step 4: Review
/review "intent classifier implementation"
```

### Pattern 2: Bug Fix

```bash
# Step 1: Triage
/fix "tokenization error in prismatic_3nl"

# Step 2: Investigation
/investigate "root cause of tokenization issue"

# Step 3: Implementation
/code "fix tokenization edge case"

# Step 4: Verification
/test "verify tokenization fix"
```

### Pattern 3: NLP Enhancement

```bash
# Step 1: Design
/orchestrate "add new language support to 3nl"

# Step 2: Implementation
/code "implement Czech language support"

# Step 3: Testing
/test "test Czech language processing"

# Step 4: Integration
/orchestrate "integrate Czech support end-to-end"
```

---

## Quality Enforcement

All agents operating on prismatic_3nl must comply with:

```yaml
constraints:
  - policy: elixir-best-practices
    enforcement: hard
  - policy: no-mercy-no-doubts
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Task Success Rate | 98%+ |
| Response Time | <5 min |
| Quality Pass Rate | 100% |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Intelligence Coordinator (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
