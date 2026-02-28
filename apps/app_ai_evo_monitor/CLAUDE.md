# CLAUDE.md - AI Evolution Monitor

## Quick Navigation

| Document | Description |
|----------|-------------|
| [Platform CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| [README.md](./README.md) | User-facing overview |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [Platform AGENTS.md](../../AGENTS.md) | Agent ecosystem |
| [Knowledge Index](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

---
## Overview

`ai_evo_monitor` is the Evolution Monitoring Engine for AI systems within the Prismatic Platform. It tracks AI system evolution over time, detects bifurcation points (sudden behavioral changes), detects concept drift, manages AI versions through checkpointing, and provides automated rollback on dangerous evolution patterns.

**Version**: 0.1.0
**Status**: Active
**Created**: 2026-02-07

## Architecture

### OTP Application

The application starts a minimal supervision tree with a `one_for_one` strategy. All state management uses ETS-backed storage for fast, concurrent access across three named tables:

- `:ai_evo_monitor_history` - Evolution observation history (bag table)
- `:ai_evo_monitor_checkpoints` - Versioned checkpoint storage (bag table)
- `:ai_evo_monitor_rollbacks` - Rollback audit records (bag table)

### Module Structure

```
lib/ai_evo_monitor/
├── application.ex           # OTP Application, minimal supervisor
├── bifurcation_detector.ex  # Bifurcation point detection (Hopf, saddle-node, pitchfork, transcritical)
├── drift_detector.ex        # Concept drift detection (Page-Hinkley, ADWIN, KSWIN)
├── evolution_history.ex     # ETS-backed observation history tracking
├── version_control.ex       # Checkpoint creation, retrieval, comparison, validation
├── rollback_manager.ex      # Automated rollback with safety assessment
├── tracker.ex               # AiAlignmentCore trait adapter (Alignable, Evolvable, Observable, Configurable, Measurable)
├── mycelial_bridge.ex       # Mycelial knowledge network propagation bridge (CRDT-based)
└── axiom_enforcer.ex        # NABLA 7-axiom enforcement for evolution operations
```

### Core Subsystems

| Subsystem | Module | Purpose |
|-----------|--------|---------|
| **Bifurcation Detection** | `BifurcationDetector` | Detects critical behavioral transitions: Hopf (oscillation onset), saddle-node (sudden appearance), pitchfork (symmetry breaking), transcritical (stability exchange) |
| **Drift Detection** | `DriftDetector` | Concept drift detection via Page-Hinkley cumulative sum test, ADWIN adaptive windowing with Hoeffding bound, and KSWIN Kolmogorov-Smirnov windowed test |
| **Evolution History** | `EvolutionHistory` | ETS-backed time series storage with windowed queries and summary statistics |
| **Version Control** | `VersionControl` | Checkpoint creation, retrieval, diff comparison, and validation |
| **Rollback Manager** | `RollbackManager` | Automated rollback decisions based on bifurcation/drift analysis with safety constraints |
| **Trait Adapter** | `Tracker` | Implements 5 AiAlignmentCore traits (Alignable, Evolvable, Observable, Configurable, Measurable) |
| **Mycelial Bridge** | `MycelialBridge` | CRDT-based (LWW register) knowledge propagation with vector clock synchronization |
| **Axiom Enforcer** | `AxiomEnforcer` | Validates operations against the 7 NABLA axioms (signal plurality, provenance, time decay, etc.) |

## Dependencies

| Dependency | Purpose |
|------------|---------|
| `ai_alignment_core` | Core alignment trait system (umbrella) |
| `jason` | JSON encoding/decoding |
| `telemetry` | Event emission for monitoring metrics |
| `stream_data` | Property-based testing (test/dev only) |

## Usage

### Start Monitoring

```elixir
# Start monitoring an AI entity
{:ok, status} = AiEvoMonitor.start_monitor(entity_id: "ai-001", metrics: [:accuracy, :loss])

# Record observations
:ok = AiEvoMonitor.record_observation("ai-001", %{metric: :accuracy, value: 0.95})
```

### Bifurcation Detection

```elixir
# Detect Hopf bifurcation (oscillation onset)
{:ok, result} = AiEvoMonitor.detect_bifurcation(time_series: [0.1, 0.1, 0.5, 0.8, 0.2, 0.9], detector: :hopf)
# => %{detected: true, type: :hopf, confidence: 0.87, point: 4, details: %{...}}

# Detect saddle-node (sudden jump)
{:ok, result} = AiEvoMonitor.detect_bifurcation(time_series: series, detector: :saddle_node)
```

### Drift Detection

```elixir
# Page-Hinkley cumulative sum test
{:ok, drift} = AiEvoMonitor.detect_drift(observations: [0.1, 0.1, 0.9, 0.9], method: :page_hinkley)

# ADWIN adaptive windowing
{:ok, drift} = AiEvoMonitor.detect_drift(observations: observations, method: :adwin)

# KSWIN Kolmogorov-Smirnov test
{:ok, drift} = AiEvoMonitor.detect_drift(observations: observations, method: :kswin)
```

### Checkpointing and Rollback

```elixir
# Create checkpoint
{:ok, checkpoint} = AiEvoMonitor.checkpoint("ai-001", %{version: "v1.0", state: %{}, metrics: %{}})

# Check if rollback is warranted
analysis = %{bifurcation: %{detected: true, type: :hopf, confidence: 0.9}, drift: %{detected: true, magnitude: 0.5}}
AiEvoMonitor.RollbackManager.should_rollback?("ai-001", analysis)
# => true

# Execute rollback
{:ok, record} = AiEvoMonitor.rollback("ai-001", "v1.0")
```

### Status and History

```elixir
# Get comprehensive status
{:ok, status} = AiEvoMonitor.get_status("ai-001")
# => %{entity_id: "ai-001", observation_count: 42, checkpoint_count: 3, ...}

# Get evolution history
{:ok, history} = AiEvoMonitor.get_history("ai-001")
```

### Mycelial Knowledge Propagation

```elixir
# Propagate evolution events
:ok = AiEvoMonitor.propagate(%{type: :evolution, data: %{}})

# Create knowledge state for synchronization
{:ok, state} = AiEvoMonitor.create_knowledge(:evolution, %{generation: 5})
```

### NABLA Axiom Enforcement

```elixir
# Validate operation against 7 NABLA axioms
op = %{signals: ["s1", "s2"], timestamp: DateTime.utc_now(), provenance: "system"}
{:ok, result} = AiEvoMonitor.AxiomEnforcer.enforce(op)
# => %{axioms_checked: 7, violations: [], compliant: true}
```

## Telemetry Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:ai_evo_monitor, :monitor, :started]` | `%{count: 1}` | `%{entity_id: ...}` |
| `[:ai_evo_monitor, :history, :record]` | `%{count: 1}` | `%{entity_id: ..., metric: ...}` |
| `[:ai_evo_monitor, :version_control, :checkpoint]` | `%{count: 1}` | `%{entity_id: ..., version: ...}` |
| `[:ai_evo_monitor, :rollback, :executed]` | `%{count: 1}` | `%{entity_id: ..., from: ..., to: ...}` |
| `[:ai_evo_monitor, :mycelial, :propagate]` | `%{count: 1}` | `%{system_id: ..., timestamp: ...}` |

## Testing

```bash
cd apps/ai_evo_monitor
mix test
mix test --cover
```

### Test Files

| File | Coverage |
|------|----------|
| `test/ai_evo_monitor_test.exs` | Facade module: start_monitor, record_observation, detect_bifurcation, detect_drift, checkpoint, rollback, get_history, get_status, propagate, create_knowledge |
| `test/ai_evo_monitor/bifurcation_detector_test.exs` | All 4 detector types, variance/mean analysis, edge cases |
| `test/ai_evo_monitor/drift_detector_test.exs` | Page-Hinkley, ADWIN, KSWIN, drift classification, magnitude |
| `test/ai_evo_monitor/evolution_history_test.exs` | Record, retrieve, series extraction, summary, windowed queries |
| `test/ai_evo_monitor/version_control_test.exs` | Checkpoint CRUD, diff, validation, latest retrieval |
| `test/ai_evo_monitor/rollback_manager_test.exs` | Rollback execution, should_rollback? decision logic, safe checkpoint |
| `test/ai_evo_monitor/tracker_test.exs` | All 5 trait implementations |
| `test/ai_evo_monitor/mycelial_bridge_test.exs` | Propagation, knowledge creation, merge |
| `test/ai_evo_monitor/axiom_enforcer_test.exs` | All 7 NABLA axioms enforcement |

## Quality Requirements

- Zero compilation warnings (`--warnings-as-errors` enabled in `mix.exs`)
- All public functions have `@spec` typespecs
- All public functions have `@doc` documentation
- `{:ok, _}` / `{:error, _}` return pattern enforced throughout
- Telemetry events emitted for all state-changing operations
- ETS tables initialized lazily with idempotent `init/0` calls

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Drift](../ai_drift/CLAUDE.md)

---

*Evolution monitoring engine for AI systems. Bifurcation detection, drift analysis, version control, and automated rollback.*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
