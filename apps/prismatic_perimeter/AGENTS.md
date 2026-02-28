# Prismatic Perimeter - Agent Deployment Guide

**Version**: 1.0.0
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

This document specifies agent deployment patterns for **prismatic_perimeter**, the External Attack Surface Management (EASM) platform.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
EASM Coordinator
       |
  +----+----+----+
  |    |    |    |
Discovery Threat Risk  Security
Expert    Intel  Expert Rating
          Expert       Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **EASM Coordinator** | DOMAIN | Attack surface decisions | `/perimeter` |
| **Threat Intel Expert** | TACTICAL | TI integration | `/investigate` |
| **Security Rating Expert** | TACTICAL | Rating calculation | `/code` |

---

## Deployment Patterns

### Pattern 1: Asset Discovery

```bash
# Step 1: Configure discovery
/orchestrate "configure asset discovery for target domain"

# Step 2: Implement scanners
/code "implement subdomain discovery"

# Step 3: Testing
/test "test discovery accuracy"

# Step 4: Integration
/perimeter "integrate discovery results"
```

### Pattern 2: Threat Intelligence

```bash
# Step 1: Source integration
/orchestrate "integrate new TI feed"

# Step 2: IOC processing
/code "implement IOC correlation"

# Step 3: Enrichment
/code "implement threat enrichment"

# Step 4: Validation
/test "validate TI accuracy"
```

### Pattern 3: Security Rating

```bash
# Step 1: Rating design
/orchestrate "design security rating algorithm"

# Step 2: Implementation
/code "implement A-F rating calculation"

# Step 3: Benchmarking
/code "implement industry percentile calculation"

# Step 4: Validation
/test "validate rating consistency"
```

---

## Perimeter-Specific Commands

| Command | Purpose |
|---------|---------|
| `/perimeter` | EASM operations |
| `/perimeter discover` | Asset discovery |
| `/perimeter monitor` | Continuous monitoring |
| `/perimeter rate` | Security rating |
| `/perimeter assess` | Risk assessment |

---

## Competitive Features

| Feature | Command |
|---------|---------|
| Security Rating | `/perimeter rate` |
| NIS2 Compliance | `/perimeter nis2` |
| Czech ZKB Compliance | `/perimeter zkb` |
| 120+ OSINT Sources | Automatic |

---

## Quality Enforcement

```yaml
constraints:
  - policy: easm-accuracy
    enforcement: hard
  - policy: nis2-compliance
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Discovery Accuracy | 95%+ |
| Rating Consistency | 98%+ |
| Detection Latency | <24h |
| TI Correlation | 90%+ |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Perimeter Core](../prismatic_perimeter_core/CLAUDE.md)** - Core components
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: EASM Coordinator (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
