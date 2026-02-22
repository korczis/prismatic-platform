# Prismatic Narrative (`prismatic_narrative`)

> Narrative Execution Layer -- converts epistemic structures into long-term consistent narrative projections while maintaining coherence across temporal boundaries.

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-active-green.svg)](https://gitlab.com/korczis/prismatic-platform)
[![Domain](https://img.shields.io/badge/Domain-epistemic-blue.svg)](https://gitlab.com/korczis/prismatic-platform)

## Overview

`prismatic_narrative` composes narratives from epistemic structures (bifurcation outputs, deduction results, belief networks) and projects them through time while preserving alternative interpretations. The module is intentionally limited by design -- it cannot persist identity or suppress alternatives, ensuring narratives remain tools for understanding rather than instruments of control.

**Key capabilities:**

- Compose coherent narratives from epistemic graphs, bifurcation outputs, and deduction results
- Project narratives forward in time with confidence decay and divergence branching
- Verify internal coherence across logical, temporal, value, and epistemic dimensions
- Transform between formats: narrative, summary, timeline, and graph representations

**Safety constraints (deliberately NOT implemented):**

- No identity persistence across sessions
- No alternative suppression mechanisms
- No authoritative narrative sealing
- No retroactive narrative modification

---

## Quick Start

```elixir
# Compose narrative from epistemic structures
{:ok, narrative} = PrismaticNarrative.compose(epistemic_graph,
  coherence_threshold: 0.7,
  max_alternatives: 5,
  style: :analytical
)

# Project narrative forward in time
{:ok, projection} = PrismaticNarrative.project(narrative, {:relative, {30, :days}},
  confidence_decay: 0.95,
  branch_on_divergence: true
)

# Verify coherence
{:ok, report} = PrismaticNarrative.verify_coherence(narrative)
report.overall_coherence  #=> 0.91

# Transform bifurcation output to narrative
{:ok, narrative} = PrismaticNarrative.transform(bifurcation_result, :narrative)

# Get module capabilities
PrismaticNarrative.info()
```

---

## Architecture

```
PrismaticNarrative (Facade)
|
+-- Composer       # Narrative composition from epistemic structures
+-- Projector      # Temporal projection with stability analysis
+-- Coherence      # Multi-dimensional coherence verification
+-- Transformer    # Format conversion (narrative/summary/timeline/graph)
+-- Telemetry      # Instrumentation and metrics
```

### Supervision Tree

```
PrismaticNarrative.Supervisor (one_for_one)
|
+-- PrismaticNarrative.Registry           # Process registry (:unique keys)
+-- PrismaticNarrative.TaskSupervisor     # Async composition tasks
+-- PrismaticNarrative.ProjectionSupervisor  # Dynamic supervisor for projection workers
+-- PrismaticNarrative.Telemetry          # Telemetry handler (conditional)
```

The supervision tree deliberately excludes persistent state storage, long-running narrative servers, and identity caching mechanisms. Narratives are ephemeral compositions, not persistent entities.

### Key Modules

| Module | Responsibility |
|--------|---------------|
| `PrismaticNarrative` | Public facade -- `compose/2`, `project/3`, `verify_coherence/1`, `transform/2`, `info/0`, `version/0` |
| `PrismaticNarrative.Composer` | Composes narratives from epistemic structures with coherence thresholds |
| `PrismaticNarrative.Projector` | Temporal projection with confidence decay and divergence branching |
| `PrismaticNarrative.Coherence` | Verifies logical, temporal, value, and epistemic consistency |
| `PrismaticNarrative.Transformer` | Converts between narrative, summary, timeline, and graph formats |
| `PrismaticNarrative.Telemetry` | Telemetry event handling and instrumentation |
| `PrismaticNarrative.Application` | OTP application lifecycle |

---

## Configuration

```elixir
# config/config.exs
config :prismatic_narrative,
  telemetry_enabled: true,
  default_coherence_threshold: 0.7,
  max_projection_branches: 3,
  projection_pool_size: 100
```

| Option | Default | Description |
|--------|---------|-------------|
| `telemetry_enabled` | `true` | Enable/disable telemetry handler |
| `default_coherence_threshold` | `0.7` | Minimum coherence score for narrative composition |
| `max_projection_branches` | `3` | Maximum branches created at divergence points |
| `projection_pool_size` | `100` | Max concurrent projection workers |

---

## API Reference

### Composition

```elixir
PrismaticNarrative.compose(epistemic_structure, opts \\ [])

# Options:
#   coherence_threshold: 0.7    - Minimum coherence score
#   max_alternatives: 5         - Alternative narratives to preserve
#   temporal_scope: :all        - :past | :present | :future | :all
#   style: :analytical          - :analytical | :descriptive | :predictive
```

### Projection

```elixir
PrismaticNarrative.project(narrative, timeline, opts \\ [])

# Timeline formats:
#   {:relative, {7, :days}}        - Relative duration
#   {:absolute, datetime}          - Absolute endpoint
#   {:until_divergence, threshold} - Until divergence threshold

# Options:
#   confidence_decay: 0.95     - Decay rate per step
#   stability_threshold: 0.3   - Minimum stability to continue
#   branch_on_divergence: true - Create branches at divergence
#   max_branches: 3            - Maximum projection branches
```

### Verification

```elixir
PrismaticNarrative.verify_coherence(narrative)
# Returns: {:ok, %{overall_coherence: float, issues: list}}
```

### Transformation

```elixir
PrismaticNarrative.transform(source, format)
# Formats: :narrative | :summary | :timeline | :graph
```

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_narrative/test

# Run with coverage
mix test apps/prismatic_narrative/test --cover

# Run specific test file
mix test apps/prismatic_narrative/test/prismatic_narrative_test.exs
```

---

## Dependencies

| Dependency | Purpose |
|-----------|---------|
| `prismatic_core` | Core platform utilities and types |
| `prismatic_bifurcation` | Bifurcation structure input |
| `prismatic_dark` | Dark epistemic pattern awareness |
| `prismatic_evil` | Adversarial epistemic patterns |
| `prismatic_blackboard` | Shared epistemic state |
| `prismatic_deduction` | Deduction result processing |
| `prismatic_traits` | Behavioral trait modeling |
| `jason` | JSON serialization |
| `telemetry` | Instrumentation |

---

## Cross-References

- [Full Documentation](CLAUDE.md)
- [Prismatic Core](../prismatic_core/README.md) -- Shared platform foundation
- [Prismatic Bifurcation](../prismatic_bifurcation/README.md) -- Bifurcation detection and analysis
- [Prismatic Deduction](../prismatic_deduction/README.md) -- Logical deduction engine
- [Prismatic Suppression](../prismatic_suppression/README.md) -- Epistemic suppression detection
- [Back to Apps Overview](../README.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
