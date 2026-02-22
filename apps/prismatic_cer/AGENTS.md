# Prismatic CER - Agent Deployment Guide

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

This document specifies agent deployment patterns for **prismatic_cer**, the Critical Entity Resilience compliance platform for Czech critical infrastructure.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Compliance Coordinator
       |
  +----+----+----+
  |    |    |    |
Screening Vetting Risk  Reporting
Expert    Expert  Expert Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical failures | `/archer-supreme` |
| **Compliance Coordinator** | DOMAIN | CER/NIS2 decisions | `/cer` |
| **Czech Legal Expert** | TACTICAL | Legal compliance | `/investigate` |
| **QA Testing** | TACTICAL | Compliance testing | `/test` |

---

## Deployment Patterns

### Pattern 1: Employee Screening

```bash
# Step 1: Configure screening
/orchestrate "configure employee screening workflow"

# Step 2: Implement checks
/code "implement criminal record check integration"

# Step 3: Testing
/test "test screening with edge cases"

# Step 4: Compliance review
/cer "review screening compliance with Law 266/2025"
```

### Pattern 2: Supplier Vetting

```bash
# Step 1: Design vetting workflow
/orchestrate "design comprehensive supplier vetting"

# Step 2: Implement beneficial owner analysis
/code "implement beneficial owner lookup"

# Step 3: Risk calculation
/code "implement priority-based risk scoring"

# Step 4: Compliance verification
/cer "verify NIS2 supply chain requirements"
```

### Pattern 3: Risk Assessment

```bash
# Step 1: Analyze requirements
/investigate "analyze CER risk requirements"

# Step 2: Implement scoring
/code "implement risk floor enforcement"

# Step 3: Testing
/test "test risk calculation with priority patterns"

# Step 4: Validation
/cer "validate risk assessment against Law 264/2025"
```

---

## CER-Specific Commands

| Command | Purpose |
|---------|---------|
| `/cer` | CER compliance operations |
| `/cer screen` | Employee screening |
| `/cer vet` | Supplier vetting |
| `/cer assess` | Risk assessment |
| `/cer report` | Compliance reporting |

---

## Compliance Frameworks

### Law 266/2025 Sb. (CER)

- Employee vetting (s.15)
- Supplier due diligence (s.18)
- Annual compliance report (s.22)

### Law 264/2025 Sb. (NIS2)

- Risk assessment (s.12)
- Continuous monitoring (s.14)
- Incident reporting (s.16)

---

## Quality Enforcement

```yaml
constraints:
  - policy: cer-compliance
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
| Compliance Rate | 100% |
| Screening Latency | <5s |
| Vetting Latency | <30s |
| Risk Accuracy | 95%+ |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Compliance](../prismatic_compliance/CLAUDE.md)** - Compliance framework
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Compliance Coordinator (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
