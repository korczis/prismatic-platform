# Prismatic Suppression (`prismatic_suppression`)

> Epistemic Suppression Detection Engine -- detects and analyzes how alternative interpretations, bifurcations, and reality plurality can be suppressed or hidden, for the purpose of prevention and defense.

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-active-green.svg)](https://gitlab.com/korczis/prismatic-platform)
[![Domain](https://img.shields.io/badge/Domain-epistemic--research-blue.svg)](https://gitlab.com/korczis/prismatic-platform)

## Overview

`prismatic_suppression` is a research and detection framework for analyzing epistemic suppression patterns. It models how information plurality can be reduced, narratives monopolized, and bifurcations erased -- exclusively for the purpose of detection and prevention.

**CRITICAL**: This is a **RESEARCH and DETECTION** tool ONLY. The "forgetting mechanism" that would make real suppression possible is **INTENTIONALLY ABSENT**. This module cannot and does not perform actual suppression.

**Key capabilities:**

- Detect 8 suppression types: visibility reduction, narrative monopoly, bifurcation erasure, plurality collapse, and more
- Model suppression mechanisms with counterfactual analysis and defense recommendations
- Analyze plurality health with diversity indices and monopoly risk scoring
- Identify normalization pressure including Overton window manipulation and consensus manufacturing
- Audit bifurcation visibility with comprehensive transparency metrics

**Safety features:**

- Research-only mode -- no actual suppression capabilities implemented
- Forgetting mechanism intentionally omitted to prevent misuse
- Read-only analysis -- cannot modify external systems
- Continuous EthicsMonitor validation every 30 seconds
- Immutable audit trail via AuditLogger
- Valid research context required before any operation

---

## Quick Start

```elixir
# Start application
{:ok, _pid} = Application.ensure_all_started(:prismatic_suppression)

# Establish research context (required before operations)
:ok = PrismaticSuppression.Ethics.validate_research_context(%{
  purpose: :research,
  institution: "Research Lab"
})

# Detect suppression in an epistemic system
{:ok, result} = PrismaticSuppression.detect_suppression(system,
  depth: :deep,
  focus: [:visibility_reduction, :narrative_monopoly],
  threshold: 0.5
)

# Analyze plurality health
{:ok, health} = PrismaticSuppression.analyze_plurality_loss(system,
  historical: true,
  recommendations: true
)

# Model suppression mechanisms (theoretical)
{:ok, model} = PrismaticSuppression.model_suppression(system, :narrative_monopoly,
  pathways: true,
  counterfactuals: true,
  defenses: true
)

# View audit trail
entries = PrismaticSuppression.AuditLogger.get_recent(50)

# End research session
:ok = PrismaticSuppression.Ethics.clear_research_context()
```

---

## Architecture

### Supervision Tree

```
PrismaticSuppression.Supervisor (one_for_one)
|
+-- Registry (PrismaticSuppression.DetectionRegistry)
+-- Task.Supervisor (PrismaticSuppression.AnalysisSupervisor)
+-- DetectionCache (GenServer)    # ETS-backed LRU cache, TTL 1h, max 10K entries
+-- AuditLogger (GenServer)       # Immutable append-only audit trail
+-- EthicsMonitor (GenServer)     # Continuous ethics validation, 30s interval
```

### Key Modules

| Module | Responsibility |
|--------|---------------|
| `PrismaticSuppression` | Public facade -- detection, modeling, plurality analysis, auditing |
| `PrismaticSuppression.Detector` | Core suppression detection engine |
| `PrismaticSuppression.Modeler` | Theoretical suppression mechanism modeling |
| `PrismaticSuppression.PluralityAnalyzer` | Plurality health and diversity analysis |
| `PrismaticSuppression.Normalization` | Normalization pressure and Overton window detection |
| `PrismaticSuppression.Audit` | Bifurcation visibility auditing |
| `PrismaticSuppression.DetectionCache` | GenServer: ETS-backed LRU detection cache |
| `PrismaticSuppression.AuditLogger` | GenServer: immutable append-only audit trail |
| `PrismaticSuppression.EthicsMonitor` | GenServer: continuous ethics constraint monitoring |
| `PrismaticSuppression.Ethics` | Ethics validation and research context management |

### Supported Suppression Types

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

---

## Configuration

```elixir
# config/config.exs
config :prismatic_suppression,
  detection_cache_ttl: 3_600,              # 1 hour
  detection_cache_max_entries: 10_000,     # Max cached results
  ethics_check_interval: 30_000,           # Ethics monitor interval (ms)
  audit_retention_hours: 48,               # Audit log retention
  default_detection_threshold: 0.5         # Default confidence threshold
```

| Option | Default | Description |
|--------|---------|-------------|
| `detection_cache_ttl` | `3_600` | Detection cache TTL in seconds |
| `detection_cache_max_entries` | `10_000` | Maximum cached detection results |
| `ethics_check_interval` | `30_000` | Ethics validation interval in ms |
| `audit_retention_hours` | `48` | Audit log retention period |
| `default_detection_threshold` | `0.5` | Default confidence threshold |

---

## API Reference

### Suppression Detection

```elixir
{:ok, result} = PrismaticSuppression.detect_suppression(system,
  depth: :deep,           # :surface | :standard | :deep
  focus: :all,            # :all | list of specific types
  threshold: 0.5          # confidence threshold
)
# Returns: %{suppression_detected: bool, patterns: list, confidence: float}
```

### Plurality Analysis

```elixir
{:ok, health} = PrismaticSuppression.analyze_plurality_loss(system,
  historical: true,
  recommendations: true
)
# Returns: %{score: float, diversity_index: float, monopoly_risk: float}
```

### Suppression Modeling

```elixir
{:ok, model} = PrismaticSuppression.model_suppression(system, :narrative_monopoly,
  pathways: true,
  counterfactuals: true,
  defenses: true
)
```

### Normalization Detection

```elixir
{:ok, analysis} = PrismaticSuppression.identify_normalization(discourse,
  overton: true,
  hegemony: true,
  manufacturing: true
)
```

### Audit and Ethics

```elixir
# Audit bifurcation visibility
{:ok, audit} = PrismaticSuppression.audit_bifurcation_visibility(system,
  depth: :comprehensive
)

# Ethics validation
:ok = PrismaticSuppression.Ethics.validate_research_context(%{purpose: :research})
PrismaticSuppression.EthicsMonitor.status()
entries = PrismaticSuppression.AuditLogger.get_recent(100)
```

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_suppression/test

# Run with coverage
mix test apps/prismatic_suppression/test --cover

# Run detection tests
mix test apps/prismatic_suppression/test --only detection

# Run ethics tests
mix test apps/prismatic_suppression/test --only ethics

# Property-based tests
mix test apps/prismatic_suppression/test --only property

# Quality checks
cd apps/prismatic_suppression && mix quality
```

---

## Dependencies

| Dependency | Purpose |
|-----------|---------|
| `prismatic_core` | Core platform utilities |
| `prismatic_bifurcation` | Bifurcation detection and analysis |
| `prismatic_dark` | Dark pattern analysis |
| `prismatic_evil` | Adversarial epistemic patterns |
| `prismatic_blackboard` | Shared epistemic state |
| `prismatic_deduction` | Logical reasoning analysis |
| `prismatic_audit` | Comprehensive audit trails |
| `libgraph` | Graph analysis |
| `statistics` | Statistical analysis |
| `timex` | Temporal analysis |

---

## Cross-References

- [Full Documentation](CLAUDE.md)
- [Prismatic Override](../prismatic_override/README.md) -- Moral disengagement detection (related ethics domain)
- [Prismatic Bifurcation](../prismatic_bifurcation/README.md) -- Bifurcation detection and analysis
- [Prismatic Dark](../prismatic_dark/README.md) -- Dark epistemic pattern analysis
- [Prismatic Narrative](../prismatic_narrative/README.md) -- Narrative execution layer
- [Prismatic Audit](../prismatic_audit/README.md) -- Comprehensive audit trails
- [Back to Apps Overview](../README.md)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
