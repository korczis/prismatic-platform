# PrismaticOverride - Moral Disengagement Detection Layer

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Mode](https://img.shields.io/badge/mode-research--only-orange.svg)]()

Detection and analysis framework for moral disengagement patterns, rationalization mechanisms, and guilt displacement strategies. Based on Albert Bandura's theory of moral disengagement.

**CRITICAL ETHICAL STANCE**: This module exists to **DETECT** and **EXPOSE** moral disengagement patterns. It does NOT generate rationalizations, provide psychological comfort, offer justifications, or create excuses.

## Navigation

- **[<- Apps Overview](../README.md)** - All applications
- **[<- Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_override` identifies the eight mechanisms through which people deactivate moral self-regulation (Bandura's framework): moral justification, euphemistic labeling, advantageous comparison, displacement of responsibility, diffusion of responsibility, disregard/distortion of consequences, dehumanization, and attribution of blame.

The module provides pattern detection, drift monitoring, and historical analysis with an ETS-backed pattern cache and continuous ethics validation.

## Key Features

- **8 Disengagement Mechanism Detectors** - Full coverage of Bandura's moral disengagement taxonomy
- **Pattern Cache** - ETS-backed LRU cache (5,000 entries, 30min TTL) for high-performance pattern reuse
- **Drift Monitor** - Tracks shifts in moral disengagement patterns over time
- **Ethics Enforcement** - Research-only validation layer ensuring detection-only usage
- **Audit Trail** - Complete operation logging for accountability
- **Severity Classification** - Pattern severity scoring (none/low/medium/high/critical)

## Architecture

### Supervision Tree

```
PrismaticOverride.Supervisor (one_for_one)
+-- Registry (PrismaticOverride.DetectionRegistry, :unique keys)
+-- Task.Supervisor (PrismaticOverride.AnalysisSupervisor)
+-- PrismaticOverride.PatternCache (GenServer, ETS-backed LRU)
+-- PrismaticOverride.DriftMonitor (GenServer)
+-- PrismaticOverride.EthicsValidator (GenServer)
```

### Module Map

| Module | Purpose |
|--------|---------|
| `PrismaticOverride` | Public facade - detect, analyze, audit operations |
| `PrismaticOverride.Detector` | Core pattern detection engine with 8 mechanism types |
| `PrismaticOverride.PatternCache` | GenServer: ETS-backed LRU cache |
| `PrismaticOverride.DriftMonitor` | GenServer: temporal pattern drift tracking |
| `PrismaticOverride.EthicsValidator` | GenServer: research-only constraint enforcement |
| `PrismaticOverride.Application` | OTP Application with supervision tree |

## Quick Start

```bash
mix deps.get && mix compile
mix test apps/prismatic_override/test
mix compile --warnings-as-errors --force
```

```elixir
# Detect moral disengagement patterns
{:ok, result} = PrismaticOverride.detect(text, depth: :deep)
# => %{patterns: [...], severity: :medium, mechanisms: [:euphemistic_labeling]}

# Analyze historical trends
{:ok, trends} = PrismaticOverride.analyze_trends(corpus, timeframe: :last_30_days)

# Get drift report
{:ok, drift} = PrismaticOverride.drift_report()
```

## Cross-References

### Related Apps

| App | Relationship |
|-----|-------------|
| [prismatic_suppression](../prismatic_suppression/README.md) | Epistemic suppression detection (sibling research module) |
| [prismatic_influence](../prismatic_influence/README.md) | Influence measurement with ethics enforcement |
| [prismatic_narrative](../prismatic_narrative/README.md) | Narrative analysis for disengagement context |
| [prismatic_dark](../prismatic_dark/README.md) | Dark pattern analysis |
| [prismatic_blackboard](../prismatic_blackboard/README.md) | Shared epistemic state |

### Glossary

| Term | Definition |
|------|-----------|
| [Epistemic Pipeline](../../sites/promo/content/glossary/epistemic-pipeline.md) | 16-level knowledge processing pipeline |
| [Belief Graph](../../sites/promo/content/glossary/belief-graph.md) | Directed acyclic graph of belief structures |
| [NABLA Infinity](../../sites/promo/content/glossary/nabla-infinity.md) | Epistemic framework with 7 axioms |
| [ETS](../../sites/promo/content/glossary/ets.md) | Erlang Term Storage backing the pattern cache |
| [GenServer](../../sites/promo/content/glossary/genserver.md) | OTP server abstraction |
| [Audit Trail](../../sites/promo/content/glossary/audit-trail.md) | Immutable operation logging |

### Academy Courses

| Course | Relevance |
|--------|----------|
| [NABLA Infinity Guide](../../sites/promo/content/academy/nabla-infinity-guide.md) | Epistemic framework underpinning detection |
| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | GenServer and supervision patterns |
| [Quality Standards](../../sites/promo/content/academy/quality-standards.md) | Quality enforcement for detection accuracy |

### Lab Experiments

| Lab | Description |
|-----|-------------|
| [Epistemic Framework](../../sites/promo/content/lab/epistemic-framework.md) | Epistemic detection and validation experiments |
| [Drift Detection](../../sites/promo/content/lab/drift-detection.md) | Pattern drift measurement experiments |
| [Agent Prototyping](../../sites/promo/content/lab/agent-prototyping.md) | Detection agent design |

### AIAD Resources

| Resource | Type | Description |
|----------|------|-------------|
| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Doctrine | Epistemic axioms governing detection |
| [Addiction Preservation](../../.aiad/doctrine/addiction-preservation.doctrine.md) | Doctrine | Contradiction preservation principles |
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Quality enforcement |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

[GHL License](../../docs/ghl/README.md)
