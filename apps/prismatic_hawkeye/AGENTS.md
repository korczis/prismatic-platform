# Prismatic Hawkeye - Agent Deployment Guide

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

This document specifies agent deployment patterns for **prismatic_hawkeye**, the Visitor Intelligence domain application.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Visitor Intel Coordinator
       |
  +----+----+----+
  |    |    |    |
Analytics Session  Company  Privacy
Expert    Expert   Resolver Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Visitor Intel Coordinator** | DOMAIN | Intelligence decisions | `/hawkeye` |
| **Analytics Expert** | TACTICAL | Analytics implementation | `/code` |
| **Privacy Expert** | TACTICAL | GDPR compliance | `/investigate` |

---

## Deployment Patterns

### Pattern 1: Visitor Tracking

```bash
# Step 1: Design tracking
/orchestrate "design visitor tracking flow"

# Step 2: Implementation
/code "implement visitor session management"

# Step 3: Privacy review
/investigate "GDPR compliance review"

# Step 4: Testing
/test "test visitor tracking end-to-end"
```

### Pattern 2: Company Intelligence

```bash
# Step 1: Enrichment design
/orchestrate "design company identification workflow"

# Step 2: IP intelligence
/code "implement IP-to-company resolution"

# Step 3: Confidence scoring
/code "implement epistemic confidence scores"

# Step 4: Validation
/test "validate company identification accuracy"
```

### Pattern 3: Intent Scoring

```bash
# Step 1: Score design
/orchestrate "design intent scoring algorithm"

# Step 2: Implementation
/code "implement engagement and intent scoring"

# Step 3: Calibration
/code "calibrate scoring thresholds"

# Step 4: Testing
/test "test scoring accuracy"
```

---

## Hawkeye-Specific Commands

| Command | Purpose |
|---------|---------|
| `/hawkeye` | Visitor intelligence operations |
| `/hawkeye track` | Start tracking |
| `/hawkeye intel` | Get intelligence |
| `/hawkeye score` | Calculate scores |
| `/hawkeye report` | Generate reports |

---

## Epistemic Considerations

All visitor intelligence operations follow Nabla Infinity principles:

- Inferences marked as hypotheses
- Abstention over false confidence
- Full provenance tracking
- GDPR-compliant PII handling

---

## Quality Enforcement

```yaml
constraints:
  - policy: gdpr-compliance
    enforcement: hard
  - policy: epistemic-honesty
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Company Identification | 80%+ |
| Intent Accuracy | 75%+ |
| GDPR Compliance | 100% |
| Latency P99 | <100ms |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Visitor Intelligence](../prismatic_visitor_intelligence/CLAUDE.md)** - Processing engine
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Visitor Intel Coordinator (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
