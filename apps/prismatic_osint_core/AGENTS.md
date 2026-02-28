# Prismatic OSINT Core - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: OSINT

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

This document specifies agent deployment patterns for **prismatic_osint_core**, the foundational OSINT behaviours and types library.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
OSINT Supreme Commander
       |
  +----+----+----+
  |    |    |    |
Sources Network Social Business
Expert  Expert Expert Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **OSINT Supreme Commander** | DOMAIN | OSINT architecture | `/osint` |
| **Sources Expert** | TACTICAL | Data source integration | `/code` |
| **QA Testing** | TACTICAL | OSINT testing | `/test` |

---

## Deployment Patterns

### Pattern 1: New OSINT Behaviour

```bash
# Step 1: Design
/orchestrate "design new OSINT behaviour for data extraction"

# Step 2: Define behaviour
/code "implement OSINT behaviour with callbacks"

# Step 3: Contract tests
/test "create contract tests for behaviour"

# Step 4: Documentation
/chronic "document behaviour with examples"
```

### Pattern 2: Source Integration

```bash
# Step 1: Analysis
/investigate "analyze new data source API"

# Step 2: Implementation
/code "implement source adapter using OSINT behaviour"

# Step 3: Testing
/test "test source adapter with mocks"

# Step 4: Integration
/orchestrate "integrate source with OSINT core"
```

### Pattern 3: Investigation Workflow

```bash
# Step 1: Intelligence gathering
/email-osint "investigate target@example.com"

# Step 2: Network analysis
/google-hacking "site:example.com"

# Step 3: Deep investigation
/investigate "comprehensive analysis of example.com"

# Step 4: Report
/orchestrate "generate OSINT report"
```

---

## OSINT-Specific Commands

| Command | Purpose |
|---------|---------|
| `/email-osint` | Email intelligence |
| `/google-hacking` | Search dorking |
| `/ghost-recon` | Stealth investigation |
| `/delta-force` | Tactical OSINT |
| `/navy-seal` | Deep dive investigation |

---

## Quality Enforcement

```yaml
constraints:
  - policy: osint-ethical-guidelines
    enforcement: hard
  - policy: elixir-best-practices
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Task Success Rate | 98%+ |
| Source Reliability | 95%+ |
| Data Quality | High |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: OSINT Supreme Commander (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
