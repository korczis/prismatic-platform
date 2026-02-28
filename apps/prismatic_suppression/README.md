# PrismaticSuppression - Epistemic Suppression Detection Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Mode](https://img.shields.io/badge/mode-research--only-orange.svg)]()

Research and detection framework for analyzing epistemic suppression patterns. Studies how alternative interpretations, bifurcations, and reality plurality can be suppressed or hidden -- for the purpose of **DETECTION and PREVENTION only**.

**CRITICAL ETHICAL NOTICE**: This module exists for research and detection purposes ONLY. The "forgetting mechanism" that would make real suppression possible is intentionally absent.

## Navigation

- **[<- Apps Overview](../README.md)** - All applications
- **[<- Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_suppression` provides a detection-only framework for identifying patterns of epistemic suppression -- situations where alternative viewpoints, bifurcation points, or plurality of interpretation are being artificially reduced. The module models 8 suppression types and provides analysis tools for plurality health, normalization pressure, and Overton window manipulation.

Every operation runs under continuous ethics monitoring (30-second intervals), requires an established research context, and produces an immutable audit trail.

## Key Features

- **8 Suppression Type Detectors** - Visibility reduction, alternative hiding, narrative monopoly, bifurcation erasure, plurality collapse, normalization pressure, Overton manipulation, consensus manufacturing
- **Plurality Health Analysis** - Diversity index, monopoly risk scoring, and plurality trend tracking
- **Continuous Ethics Monitoring** - EthicsMonitor GenServer validates constraints every 30 seconds
- **Immutable Audit Trail** - AuditLogger records every operation in append-only ETS ordered set
- **Research Context Enforcement** - Valid purpose (`:research`, `:defensive`, `:analysis`, `:detection`, `:academic`) required
- **Detection Cache** - ETS-backed LRU cache (10,000 entries, 1-hour TTL)
- **Normalization Detection** - Overton window shifts, hegemonic discourse, manufactured consensus
- **Visibility Auditing** - Bifurcation visibility audits with Gini coefficient analysis

## Architecture

### Supervision Tree

```
PrismaticSuppression.Supervisor (one_for_one)
+-- Registry (PrismaticSuppression.DetectionRegistry, :unique keys)
+-- Task.Supervisor (PrismaticSuppression.AnalysisSupervisor)
+-- PrismaticSuppression.DetectionCache (GenServer, ETS-backed LRU)
+-- PrismaticSuppression.AuditLogger (GenServer, append-only)
+-- PrismaticSuppression.EthicsMonitor (GenServer, 30s checks)
```

### Module Map

| Module | Purpose |
|--------|---------|
| `PrismaticSuppression` | Public facade - detect, analyze, audit operations |
| `PrismaticSuppression.Detector` | Core detection engine with 8 suppression types |
| `PrismaticSuppression.DetectionCache` | GenServer: ETS-backed LRU cache |
| `PrismaticSuppression.AuditLogger` | GenServer: immutable audit trail |
| `PrismaticSuppression.EthicsMonitor` | GenServer: continuous ethics validation |
| `PrismaticSuppression.PluralityAnalyzer` | Plurality health and diversity analysis |
| `PrismaticSuppression.Normalization` | Normalization detection engine |
| `PrismaticSuppression.Audit` | Visibility auditing with Gini coefficient |
| `PrismaticSuppression.Ethics` | Research context validation |
| `PrismaticSuppression.Modeler` | Suppression pattern modeling |
| `PrismaticSuppression.Application` | OTP Application with supervision tree |

### Safety Architecture (7 Layers)

1. **Research-Only Mode** - No actual suppression capabilities
2. **Forgetting Mechanism Absent** - Intentionally omitted
3. **Read-Only Analysis** - Cannot modify external systems
4. **Continuous Monitoring** - EthicsMonitor every 30 seconds
5. **Complete Audit Trail** - All operations logged immutably
6. **Research Context Required** - Valid purpose mandatory
7. **PII Detection** - Warns on personal information targets

### Suppression Types

| Type | Description |
|------|-------------|
| `:visibility_reduction` | Reduced visibility of alternatives |
| `:alternative_hiding` | Active hiding of alternative views |
| `:narrative_monopoly` | Single narrative dominance |
| `:bifurcation_erasure` | Removal of decision branch points |
| `:plurality_collapse` | Loss of epistemic diversity |
| `:normalization_pressure` | Pressure toward single "normal" |
| `:overton_manipulation` | Window of acceptable discourse manipulation |
| `:consensus_manufacturing` | Artificial consensus creation |

## Quick Start

```bash
mix deps.get && mix compile
mix test apps/prismatic_suppression/test
mix compile --warnings-as-errors --force
```

```elixir
# Establish research context (REQUIRED)
:ok = PrismaticSuppression.Ethics.validate_research_context(%{
  purpose: :research, institution: "Research Lab"
})

# Detect suppression patterns
{:ok, result} = PrismaticSuppression.detect_suppression(system,
  depth: :deep, threshold: 0.5)

# Analyze plurality health
{:ok, health} = PrismaticSuppression.analyze_plurality_loss(system,
  historical: true, recommendations: true)

# Identify normalization patterns
{:ok, analysis} = PrismaticSuppression.identify_normalization(discourse,
  overton: true, hegemony: true, manufacturing: true)

# Audit bifurcation visibility
{:ok, audit} = PrismaticSuppression.audit_bifurcation_visibility(system,
  depth: :comprehensive, generate_trail: true)

# View audit trail
entries = PrismaticSuppression.AuditLogger.get_recent(50)
```

## Cross-References

### Related Apps

| App | Relationship |
|-----|-------------|
| [prismatic_override](../prismatic_override/README.md) | Moral disengagement detection (sibling research module) |
| [prismatic_bifurcation](../prismatic_bifurcation/README.md) | Bifurcation detection and analysis |
| [prismatic_dark](../prismatic_dark/README.md) | Dark pattern analysis |
| [prismatic_blackboard](../prismatic_blackboard/README.md) | Shared epistemic state |
| [prismatic_deduction](../prismatic_deduction/README.md) | Logical reasoning analysis |
| [prismatic_audit](../prismatic_audit/README.md) | Comprehensive audit trail integration |

### Glossary

| Term | Definition |
|------|-----------|
| [Epistemic Pipeline](../../sites/promo/content/glossary/epistemic-pipeline.md) | Multi-level knowledge processing pipeline |
| [Signal Plurality](../../sites/promo/content/glossary/signal-plurality.md) | Multiple independent signals - plurality collapse is key suppression type |
| [Belief Graph](../../sites/promo/content/glossary/belief-graph.md) | Suppression patterns affect belief connectivity |
| [Trinity Gate](../../sites/promo/content/glossary/trinity-gate.md) | Detection results pass through Trinity Gate |
| [Audit Trail](../../sites/promo/content/glossary/audit-trail.md) | Ethics enforcement relies on complete audit trails |
| [ETS](../../sites/promo/content/glossary/ets.md) | Backing store for detection cache and audit log |
| [GenServer](../../sites/promo/content/glossary/genserver.md) | DetectionCache, AuditLogger, EthicsMonitor are GenServers |

### Academy Courses

| Course | Relevance |
|--------|----------|
| [NABLA Infinity Guide](../../sites/promo/content/academy/nabla-infinity-guide.md) | Suppression detection grounded in NABLA axioms |
| [Agent Orchestration](../../sites/promo/content/academy/agent-orchestration.md) | Distributed detection campaigns |
| [Quality Standards](../../sites/promo/content/academy/quality-standards.md) | Detection accuracy enforcement |
| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | GenServer and supervision patterns |

### Lab Experiments

| Lab | Description |
|-----|-------------|
| [Epistemic Framework](../../sites/promo/content/lab/epistemic-framework.md) | Epistemic detection and validation |
| [Drift Detection](../../sites/promo/content/lab/drift-detection.md) | Subtle epistemic state shifts related to normalization |
| [Architecture Validation](../../sites/promo/content/lab/architecture-validation.md) | Safety architecture and ethics enforcement validation |

### AIAD Resources

| Resource | Type | Description |
|----------|------|-------------|
| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Doctrine | Epistemic framework governing detection |
| [Addiction Preservation](../../.aiad/doctrine/addiction-preservation.doctrine.md) | Doctrine | Preserving contradictory signals |
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Quality enforcement |
| [Elixir Best Practices](../../.aiad/policies/elixir-best-practices.policy.md) | Policy | Mandatory Elixir code standards |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
