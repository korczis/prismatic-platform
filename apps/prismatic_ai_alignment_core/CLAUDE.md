# CLAUDE.md - AI Alignment Core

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

**AI Alignment Core** is the foundational trait-based architecture for AI alignment operations across the Prismatic Platform. It defines 12 traits, 8 protocols, 6 behaviors, an adapter macro with compile-time verification, and automated contract tests following the `PrismaticStorageCore` pattern.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP
**Statistics**: 30+ modules | 12 traits | 8 protocols | 6 behaviors

## Purpose

- **Trait System** - 12 core traits defining alignment adapter requirements across 4 categories
- **Adapter Macro** - Compile-time trait verification with `@after_compile` enforcement
- **Contract Tests** - Automated compliance testing macro generating tests per trait
- **Health Monitoring** - Runtime trait loading verification and adapter discovery
- **Protocol/Behavior Layer** - 8 cross-module protocols and 6 GenServer behavior templates

## Architecture

### Directory Structure

```
apps/ai_alignment_core/
├── lib/ai_alignment_core/
│   ├── adapter.ex            # Adapter macro with compile-time verification
│   ├── application.ex        # OTP Application
│   ├── contract_test.ex      # Automated contract testing macro
│   ├── health.ex             # Runtime health monitoring
│   ├── telemetry.ex          # Telemetry integration
│   ├── traits.ex             # Trait registry (all/core/analysis/evolution/integration)
│   ├── traits/               # 12 individual trait modules
│   │   ├── alignable.ex      # Core alignment assessment
│   │   ├── value_assessable.ex # Value system assessment
│   │   ├── safety_checkable.ex # Safety constraint verification
│   │   ├── interpretable.ex  # Model explanation
│   │   ├── transparent.ex    # Provenance tracking
│   │   ├── measurable.ex     # Metric computation
│   │   ├── evolvable.ex      # Drift detection, checkpointing
│   │   ├── verifiable.ex     # Formal property verification
│   │   ├── mycelializable.ex # CRDT-based knowledge sync
│   │   ├── epistemic_aware.ex # NABLA axiom compliance
│   │   ├── observable.ex     # Event emission
│   │   └── configurable.ex   # Runtime configuration
│   ├── protocols/            # 8 cross-module protocols
│   │   ├── alignment_protocol.ex   # Alignment assessment messaging
│   │   ├── decision_protocol.ex    # Decision routing
│   │   ├── epistemic_protocol.ex   # Epistemic operations
│   │   ├── event_protocol.ex       # Event emission
│   │   ├── evolution_protocol.ex   # Evolution tracking
│   │   ├── metric_protocol.ex      # Metric computation
│   │   ├── sync_protocol.ex        # Knowledge synchronization
│   │   └── verification_protocol.ex # Verification messaging
│   └── behaviors/            # 6 GenServer behavior templates
│       ├── alignment_engine.ex        # Alignment assessment GenServer
│       ├── evolution_observer.ex      # Evolution tracking GenServer
│       ├── interpretability_analyzer.ex # Interpretation GenServer
│       ├── safety_monitor.ex          # Safety monitoring GenServer
│       ├── transparency_tracker.ex    # Transparency tracking GenServer
│       └── value_assessor.ex          # Value assessment GenServer
├── test/
└── mix.exs
```

### Trait Categories

| Category | Traits | Purpose |
|----------|--------|---------|
| **Core Alignment** | Alignable, ValueAssessable, SafetyCheckable | Fundamental alignment operations |
| **Analysis** | Interpretable, Transparent, Measurable | Explanation, audit, metrics |
| **Evolution** | Evolvable, Verifiable | Drift detection, formal verification |
| **Integration** | Mycelializable, EpistemicAware, Observable, Configurable | Platform connectivity |

### Trait Required Callbacks

| Trait | Required Callbacks |
|-------|-------------------|
| `Alignable` | `assess_alignment/3`, `enforce_alignment/3` |
| `ValueAssessable` | `define_value_system/3`, `assess_values/3` |
| `SafetyCheckable` | `check_safety/3`, `register_constraint/3`, `halt_on_violation/3` |
| `Interpretable` | `explain/3`, `feature_importance/3` |
| `Transparent` | `track_provenance/3`, `generate_report/3` |
| `Measurable` | `define_metric/3`, `compute_metric/3` |
| `Evolvable` | `track_evolution/3`, `detect_drift/3`, `checkpoint/3` |
| `Verifiable` | `verify_property/3` |
| `Mycelializable` | `create_knowledge_state/3`, `propagate_knowledge/3`, `merge_knowledge/4` |
| `EpistemicAware` | `enforce_axioms/3`, `trinity_gate_validate/3` |
| `Observable` | `subscribe/3`, `emit_event/3` |
| `Configurable` | `configure/3`, `get_config/1` |

### Protocols

| Protocol | Purpose |
|----------|---------|
| `AlignmentProtocol` | Cross-module alignment assessment messaging |
| `DecisionProtocol` | Decision routing between adapters |
| `EpistemicProtocol` | Epistemic operation dispatch |
| `EventProtocol` | Event emission and subscription |
| `EvolutionProtocol` | Evolution and drift tracking |
| `MetricProtocol` | Metric computation dispatch |
| `SyncProtocol` | Knowledge synchronization |
| `VerificationProtocol` | Formal verification messaging |

### Behaviors (GenServer Templates)

| Behavior | Purpose |
|----------|---------|
| `AlignmentEngine` | GenServer for alignment assessment with `init_engine/1`, `handle_assessment/3` |
| `EvolutionObserver` | GenServer for evolution tracking |
| `InterpretabilityAnalyzer` | GenServer for model explanation |
| `SafetyMonitor` | GenServer for safety monitoring |
| `TransparencyTracker` | GenServer for provenance tracking |
| `ValueAssessor` | GenServer for value assessment |

## Usage

### Creating an Adapter

```elixir
defmodule MyAlignmentAdapter do
  use AiAlignmentCore.Adapter,
    traits: [
      AiAlignmentCore.Traits.Alignable,
      AiAlignmentCore.Traits.SafetyCheckable
    ]

  defstruct [:config, :state]

  # Required Alignable callbacks
  def assess_alignment(_adapter, _subject, _opts), do: {:ok, %{score: 0.9}}
  def enforce_alignment(_adapter, _subject, _opts), do: {:ok, :enforced}

  # Required SafetyCheckable callbacks
  def check_safety(_adapter, _subject, _opts), do: {:ok, %{safe: true}}
  def register_constraint(_adapter, _spec, _opts), do: {:ok, :registered}
  def halt_on_violation(_adapter, _violation, _opts), do: :ok
end
```

### Runtime Trait Verification

```elixir
# List all 12 traits
AiAlignmentCore.list_traits()
# => [AiAlignmentCore.Traits.Alignable, ...]

# List by category
AiAlignmentCore.Traits.core()      # => [Alignable, ValueAssessable, SafetyCheckable]
AiAlignmentCore.Traits.analysis()  # => [Interpretable, Transparent, Measurable]
AiAlignmentCore.Traits.evolution() # => [Evolvable, Verifiable]
AiAlignmentCore.Traits.integration() # => [Mycelializable, EpistemicAware, Observable, Configurable]

# Verify traits at runtime
AiAlignmentCore.verify_traits(adapter, [AiAlignmentCore.Traits.Alignable])
# => :ok
```

### Contract Testing

```elixir
defmodule MyAdapterContractTest do
  use ExUnit.Case, async: true
  use AiAlignmentCore.ContractTest,
    adapter_module: MyAlignmentAdapter,
    adapter_factory: &MyAlignmentAdapter.new/0,
    traits: [
      AiAlignmentCore.Traits.Alignable,
      AiAlignmentCore.Traits.SafetyCheckable
    ]
end
```

### Health Monitoring

```elixir
# Verify all 12 traits are loaded
:ok = AiAlignmentCore.Health.check_trait_system()

# Discover all registered adapters
adapters = AiAlignmentCore.Health.list_loaded_adapters()

# Verify adapter contracts
:ok = AiAlignmentCore.Health.verify_adapter_contracts(MyAdapter)

# System status
status = AiAlignmentCore.Health.system_status()
# => %{trait_system: :ok, trait_count: 12, adapter_count: 3, adapters: [...], timestamp: ...}
```

### Using GenServer Behaviors

```elixir
defmodule MyEngine do
  use AiAlignmentCore.Behaviors.AlignmentEngine

  @impl true
  def init_engine(opts), do: {:ok, %{config: opts}}

  @impl true
  def handle_assessment(subject, opts, state) do
    result = perform_assessment(subject, opts)
    {:reply, {:ok, result}, state}
  end
end

# Start and use
{:ok, _} = MyEngine.start_link([])
{:ok, result} = MyEngine.assess(pid, %{action: "approve"}, [])
```

## Testing

```bash
# Run tests
mix test --app ai_alignment_core

# Coverage
mix test --app ai_alignment_core --cover
```

### Test Structure

- `test/ai_alignment_core_test.exs` - Core API tests
- `test/ai_alignment_core/` - Module-specific tests

## Dependencies

| Package | Purpose |
|---------|---------|
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |
| `ex_doc` ~> 0.31 | Documentation (dev) |

Note: No umbrella dependencies -- this is the core library that other AI alignment apps depend on.

## Integration Points

| Consumer | Purpose |
|----------|---------|
| `ai_value_align` | Implements ValueAssessable, Mycelializable traits |
| `ai_safety` | Implements SafetyCheckable, Verifiable traits |
| `ai_interpretability` | Implements Interpretable, Measurable traits |
| `ai_transparency` | Implements Transparent, Observable traits |
| `ai_metacognitive` | Implements EpistemicAware, Verifiable traits |
| `ai_drift` | Implements Evolvable trait |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Safety](../ai_safety/CLAUDE.md)
- [AI Value Align](../ai_value_align/CLAUDE.md)
- [AI Interpretability](../ai_interpretability/CLAUDE.md)
- [AI Transparency](../ai_transparency/CLAUDE.md)
- [AI Metacognitive](../ai_metacognitive/CLAUDE.md)

---

**Built for AI alignment. The trait foundation for responsible AI.**

*AI Alignment Core v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
