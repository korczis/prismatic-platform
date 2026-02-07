# AI Transparency - Accountability and Provenance Engine

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()

## Navigation

| Link | Description |
|------|-------------|
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture & development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [Platform CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

AI Transparency is a transparency and accountability engine for AI systems providing data provenance tracking, decision audit trails, transparency reporting, and metric computation. Implements Alignable, Transparent, Observable, and Configurable traits from AiAlignmentCore. Uses ETS-backed storage for all records.

## Key Features

| Feature | Description |
|---------|-------------|
| **Data Provenance** | Track data lineage including sources, transformations, and entity relationships |
| **Decision Audit** | Maintain immutable audit trails for all AI decisions with reasoning, inputs, outputs, and confidence |
| **Transparency Reporting** | Generate comprehensive transparency reports for entities or time periods |
| **Metric Computation** | Compute transparency metrics (coverage, completeness, audit depth) |
| **Mycelial Propagation** | Distribute transparency events through the knowledge network |

## Quick Start

```bash
# Run tests
mix test --app ai_transparency

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Architecture

```
lib/ai_transparency/
  application.ex        # OTP Application
  axiom_enforcer.ex     # NABLA axiom compliance
  data_provenance.ex    # Data lineage tracking and retrieval
  decision_audit.ex     # Immutable decision audit trail
  metrics.ex            # Transparency metric computation
  mycelial_bridge.ex    # Mycelial network integration
  reporting.ex          # Transparency report generation
  tracker.ex            # Core tracking engine
```

## Audit Filtering

| Filter | Type | Description |
|--------|------|-------------|
| `:system_id` | string | Filter by AI system |
| `:action` | atom | Filter by action type |
| `:from` | DateTime | Start of time range |
| `:to` | DateTime | End of time range |

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
cd apps/ai_transparency && mix test
```

## Related Documentation

- [CLAUDE.md](./CLAUDE.md) - Full architecture and development guide
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system foundation
- [AI Interpretability](../ai_interpretability/CLAUDE.md) - Model explainability
- [Platform Documentation](../../CLAUDE.md) - Main platform docs

---

*AI Transparency v0.1.0 | Prismatic Platform*
