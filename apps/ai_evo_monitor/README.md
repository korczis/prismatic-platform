# AI Evolution Monitor - AI System Evolution Tracking Engine

[![Status](https://img.shields.io/badge/status-Active-green.svg)]()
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

AI Evolution Monitor is the Evolution Monitoring Engine for AI systems within the Prismatic Platform. It tracks AI system evolution over time, detects bifurcation points (sudden behavioral changes), detects concept drift, manages AI versions through checkpointing, and provides automated rollback on dangerous evolution patterns. All state management uses ETS-backed storage for fast, concurrent access.

## Key Features

| Feature | Description |
|---------|-------------|
| **Bifurcation Detection** | Hopf, saddle-node, pitchfork, and transcritical bifurcation detection |
| **Drift Detection** | Page-Hinkley, ADWIN, and KSWIN concept drift detection methods |
| **Evolution History** | ETS-backed time series storage with windowed queries and summary statistics |
| **Version Control** | Checkpoint creation, retrieval, diff comparison, and validation |
| **Rollback Manager** | Automated rollback decisions based on bifurcation/drift analysis |
| **Mycelial Bridge** | CRDT-based knowledge propagation with vector clock synchronization |
| **Axiom Enforcer** | Validates operations against the 7 NABLA axioms |

## Quick Start

```bash
# Run tests
mix test --app ai_evo_monitor

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Architecture

```
lib/ai_evo_monitor/
  application.ex           # OTP Application, minimal supervisor
  bifurcation_detector.ex  # 4 bifurcation type detectors
  drift_detector.ex        # Page-Hinkley, ADWIN, KSWIN
  evolution_history.ex     # ETS-backed observation history
  version_control.ex       # Checkpoint CRUD and diff
  rollback_manager.ex      # Automated rollback with safety assessment
  tracker.ex               # AiAlignmentCore trait adapter
  mycelial_bridge.ex       # CRDT-based knowledge propagation
  axiom_enforcer.ex        # NABLA 7-axiom enforcement
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Core alignment trait system (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
cd apps/ai_evo_monitor && mix test
```

## Related Documentation

- [CLAUDE.md](./CLAUDE.md) - Full architecture and development guide
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system foundation
- [AI Drift](../ai_drift/CLAUDE.md) - Statistical drift detection
- [Platform Documentation](../../CLAUDE.md) - Main platform docs

---

*AI Evolution Monitor v0.1.0 | Prismatic Platform*
