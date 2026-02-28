# Prismatic Nabla - Agent Deployment Guide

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

This document specifies agent deployment patterns for **prismatic_nabla**, the epistemic uncertainty framework implementing the Nabla Infinity doctrine.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Epistemic Coordinator
       |
  +----+----+----+
  |    |    |    |
Trinity  Belief  Confidence Signal
Gate     Expert  Expert     Expert
Expert
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Axiom violations | `/archer-supreme` |
| **Epistemic Coordinator** | DOMAIN | Uncertainty decisions | `/nabla` |
| **Trinity Gate Expert** | TACTICAL | Formal verification | `/lean` |
| **Belief Expert** | TACTICAL | Belief management | `/code` |

---

## Deployment Patterns

### Pattern 1: Belief Formation

```bash
# Step 1: Signal collection
/orchestrate "collect signals for belief formation"

# Step 2: Belief construction
/code "construct belief with provenance"

# Step 3: Confidence calculation
/code "calculate epistemic confidence"

# Step 4: Validation
/nabla "validate belief meets axioms"
```

### Pattern 2: Trinity Gate Verification

```bash
# Step 1: Structural check
/nabla "verify structural consistency"

# Step 2: Logical check
/nabla "verify logical consistency"

# Step 3: Formal check
/lean "verify formal necessity"

# Step 4: Gate passage
/nabla "record trinity gate passage"
```

### Pattern 3: Uncertainty Quantification

```bash
# Step 1: Uncertainty analysis
/investigate "analyze uncertainty sources"

# Step 2: Quantification
/code "implement uncertainty quantification"

# Step 3: Propagation
/code "implement uncertainty propagation"

# Step 4: Validation
/test "validate uncertainty calculations"
```

---

## Nabla-Specific Commands

| Command | Purpose |
|---------|---------|
| `/nabla` | Epistemic operations |
| `/nabla believe` | Form belief |
| `/nabla verify` | Trinity verification |
| `/nabla confidence` | Calculate confidence |
| `/nabla trace` | Provenance trace |

---

## 7 Non-Negotiable Axioms

| Axiom | Enforcement |
|-------|-------------|
| Signal Plurality | HARD |
| Contradiction Evidence | HARD |
| Absence Informative | SOFT |
| Time Decay | HARD |
| Unknown Valid | HARD |
| Source Independence | SOFT |
| Provenance Mandatory | HARD |

---

## Quality Enforcement

```yaml
constraints:
  - policy: nabla-infinity-axioms
    enforcement: hard
  - policy: trinity-gate
    enforcement: hard
  - policy: quality-gates
    enforcement: hard
```

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Axiom Compliance | 100% |
| Trinity Gate Pass | Required |
| Confidence Accuracy | 95%+ |
| Provenance Complete | 100% |

---

## Related Documentation

- **[README.md](./README.md)** - User documentation
- **[CLAUDE.md](./CLAUDE.md)** - Development guide
- **[Nabla Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md)** - Full doctrine
- **[Platform AGENTS.md](../../AGENTS.md)** - Complete agent ecosystem

---

**Authority**: Epistemic Coordinator (Domain Supreme)
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
