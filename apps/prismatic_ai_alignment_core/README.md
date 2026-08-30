# Aplikace Prismatic AI Alignment Core — Jádro slazení AI (Prismatic AI Alignment Core)

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Domain](https://img.shields.io/badge/Domain-AI%20Safety-red.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_ai_alignment_core` je základní knihovna definující 12 traitů, 8 protokolů, 6 GenServer behavioru, adapter makro s ověřením v době kompilace a automatizované kontraktní testy pro operace slazení AI (AI alignment). Sleduje stejný architektonický vzor jako `PrismaticStorageCore` a poskytuje trait-based architekturu, vůči které všechny aplikace AI alignmentu implementují své adaptéry. Jde o knihovnu bez umbrella závislostí — slouží jako fundament, na kterém staví ostatní AI alignment moduly.

Traity jsou organizovány do 4 kategorií: Core Alignment (Alignable, ValueAssessable, SafetyCheckable) pokrývá fundamentální alignment operace, Analysis (Interpretable, Transparent, Measurable) pokrývá vysvětlení, audit a metriky, Evolution (Evolvable, Verifiable) řeší detekci driftu a formální verifikaci a Integration (Mycelializable, EpistemicAware, Observable, Configurable) zajišťuje konektivitu napříč platformou. Každý trait specifikuje povinné callbacky — například Alignable vyžaduje `assess_alignment/3` a `enforce_alignment/3`, Mycelializable vyžaduje `create_knowledge_state/3`, `propagate_knowledge/3` a `merge_knowledge/4` (CRDT-based knowledge sync).

Adapter makro vynucuje compliance přes `@after_compile` hook — pokud adaptér deklaruje implementaci traitu, ale nemá všechny požadované callbacky, kompilace selže. ContractTest makro automaticky generuje testovací sadu pro každý implementovaný trait. Health modul v runtime ověřuje, že všech 12 traitů je nahráno, a poskytuje discovery mechanismus pro zaregistrované adaptéry. Konzumentskými aplikacemi jsou `app_ai_value_align`, `app_ai_safety`, `app_ai_interpretability`, `app_ai_transparency`, `app_ai_metacognitive` a `app_ai_evo_monitor` — každá implementuje podmnožinu traitů relevantní pro svou doménu.

Modul je navržen jako trvalá architektonická základna pro odpovědnou AI v rámci celé platformy. Trait-based přístup zajišťuje, že nové AI moduly se mohou snadno připojit do ekosystému slazení tím, že implementují požadované rozhraní bez nutnosti znalosti vnitřních detailů ostatních modulů. Protokoly umožňují odeslání zpráv napříč adaptéry — například AlignmentProtocol pro přenos výsledků hodnocení slazení, EpistemicProtocol pro distribuci epistemických operací nebo SyncProtocol pro synchronizaci znalostí přes mycelial síť. GenServer behaviory poskytují připravené šablony pro nejčastější vzory — alignment engine, safety monitor, value assessor, transparency tracker — a tím urychlují vývoj nových adaptérů. Tato vrstva separace zaručuje, že platforma může růst o nové AI služby, aniž by docházelo k narušení kontraktu mezi stávajícími moduly.

## Original English content

**Foundational trait-based architecture for AI alignment operations across the Prismatic Platform.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture and development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

`prismatic_ai_alignment_core` is the foundational library defining 12 traits, 8 protocols, 6 behaviors, an adapter macro with compile-time verification, and automated contract tests for AI alignment operations. It follows the `PrismaticStorageCore` pattern to provide a trait-based architecture that all AI alignment apps implement against.

This is a zero-dependency core library -- it has no umbrella dependencies and serves as the foundation that other AI alignment apps depend on.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| 12 Core Traits | Alignable, ValueAssessable, SafetyCheckable, Interpretable, Transparent, Measurable, Evolvable, Verifiable, Mycelializable, EpistemicAware, Observable, Configurable | Implemented |
| 8 Protocols | Cross-module messaging for alignment, decision, epistemic, event, evolution, metric, sync, verification | Implemented |
| 6 GenServer Behaviors | Template behaviors for alignment engines, safety monitors, value assessors | Implemented |
| Adapter Macro | Compile-time trait verification with `@after_compile` enforcement | Implemented |
| Contract Tests | Automated compliance testing macro generating tests per trait | Implemented |
| Health Monitoring | Runtime trait loading verification and adapter discovery | Implemented |

## Architecture

```
lib/ai_alignment_core/
├── adapter.ex              # Adapter macro with compile-time verification
├── application.ex          # OTP Application
├── contract_test.ex        # Automated contract testing macro
├── health.ex               # Runtime health monitoring
├── telemetry.ex            # Telemetry integration
├── traits.ex               # Trait registry (all/core/analysis/evolution/integration)
├── traits/                 # 12 individual trait modules
│   ├── alignable.ex        # Core alignment assessment
│   ├── value_assessable.ex # Value system assessment
│   ├── safety_checkable.ex # Safety constraint verification
│   ├── interpretable.ex    # Model explanation
│   ├── transparent.ex      # Provenance tracking
│   ├── measurable.ex       # Metric computation
│   ├── evolvable.ex        # Drift detection, checkpointing
│   ├── verifiable.ex       # Formal property verification
│   ├── mycelializable.ex   # CRDT-based knowledge sync
│   ├── epistemic_aware.ex  # NABLA axiom compliance
│   ├── observable.ex       # Event emission
│   └── configurable.ex     # Runtime configuration
├── protocols/              # 8 cross-module protocols
│   ├── alignment_protocol.ex
│   ├── decision_protocol.ex
│   ├── epistemic_protocol.ex
│   ├── event_protocol.ex
│   ├── evolution_protocol.ex
│   ├── metric_protocol.ex
│   ├── sync_protocol.ex
│   └── verification_protocol.ex
└── behaviors/              # 6 GenServer behavior templates
    ├── alignment_engine.ex
    ├── evolution_observer.ex
    ├── interpretability_analyzer.ex
    ├── safety_monitor.ex
    ├── transparency_tracker.ex
    └── value_assessor.ex
```

### Trait Categories

| Category | Traits | Purpose |
|----------|--------|---------|
| **Core Alignment** | Alignable, ValueAssessable, SafetyCheckable | Fundamental alignment operations |
| **Analysis** | Interpretable, Transparent, Measurable | Explanation, audit, metrics |
| **Evolution** | Evolvable, Verifiable | Drift detection, formal verification |
| **Integration** | Mycelializable, EpistemicAware, Observable, Configurable | Platform connectivity |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_ai_alignment_core, in_umbrella: true}
```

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
AiAlignmentCore.Traits.core()        # => [Alignable, ValueAssessable, SafetyCheckable]
AiAlignmentCore.Traits.analysis()    # => [Interpretable, Transparent, Measurable]
AiAlignmentCore.Traits.evolution()   # => [Evolvable, Verifiable]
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

# System status
status = AiAlignmentCore.Health.system_status()
# => %{trait_system: :ok, trait_count: 12, adapter_count: 3, ...}
```

## Key Modules

| Module | Purpose |
|--------|---------|
| `AiAlignmentCore` | Main API and trait listing |
| `AiAlignmentCore.Adapter` | Compile-time trait verification macro |
| `AiAlignmentCore.ContractTest` | Automated compliance test generation |
| `AiAlignmentCore.Health` | Runtime health monitoring and adapter discovery |
| `AiAlignmentCore.Traits` | Trait registry with category accessors |
| `AiAlignmentCore.Behaviors.*` | GenServer templates for alignment engines |
| `AiAlignmentCore.Protocols.*` | Cross-module messaging protocols |

## Configuration

No special configuration required. This is a pure library with no runtime state beyond what consumers provide.

```elixir
# No configuration needed -- zero-config library
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

**Note**: No umbrella dependencies. This is the core library that other AI alignment apps depend on.

## Testing

```bash
# Run all tests
mix test apps/prismatic_ai_alignment_core

# Run with coverage
mix test apps/prismatic_ai_alignment_core --cover

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Consumer Apps

| App | Traits Implemented |
|-----|-------------------|
| `app_ai_value_align` | ValueAssessable, Mycelializable |
| `app_ai_safety` | SafetyCheckable, Verifiable |
| `app_ai_interpretability` | Interpretable, Measurable |
| `app_ai_transparency` | Transparent, Observable |
| `app_ai_metacognitive` | EpistemicAware, Verifiable |
| `app_ai_evo_monitor` | Alignable, Evolvable, Observable, Configurable, Measurable |

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Full Documentation](CLAUDE.md)** -- Complete trait reference, protocol specs, behavior templates
- **[AI Value Align](../app_ai_value_align/README.md)** -- Implements ValueAssessable and Mycelializable traits
- **[AI Safety](../app_ai_safety/README.md)** -- Implements SafetyCheckable and Verifiable traits
- **[AI Interpretability](../app_ai_interpretability/README.md)** -- Implements Interpretable and Measurable traits
- **[AI Transparency](../app_ai_transparency/README.md)** -- Implements Transparent and Observable traits

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **Compile-Time Safety** -- All trait implementations verified at compile time
- **Contract Testing** -- Automated compliance verification for all adapters

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Trait-Based Architecture** | **The Foundation for Responsible AI**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Used By

Apps that depend on this one:

- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)

### Sibling Apps — AI Safety & Alignment

- `prismatic_ai_alignment_core` _(this app)_
- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticAiAlignmentCore`
- `PrismaticAiAlignmentCore.Adapter`
- `PrismaticAiAlignmentCore.Application`
- `PrismaticAiAlignmentCore.Behaviors.AlignmentEngine`
- `PrismaticAiAlignmentCore.Behaviors.EvolutionObserver`
- `PrismaticAiAlignmentCore.Behaviors.InterpretabilityAnalyzer`
- `PrismaticAiAlignmentCore.Behaviors.SafetyMonitor`
- `PrismaticAiAlignmentCore.Behaviors.TransparencyTracker`
- `PrismaticAiAlignmentCore.Behaviors.ValueAssessor`
- `PrismaticAiAlignmentCore.ContractTest`
- `PrismaticAiAlignmentCore.Health`
- `PrismaticAiAlignmentCore.Telemetry`
- `PrismaticAiAlignmentCore.Traits`
- `PrismaticAiAlignmentCore.Traits.Alignable`
- `PrismaticAiAlignmentCore.Traits.Configurable`
- `PrismaticAiAlignmentCore.Traits.EpistemicAware`
- `PrismaticAiAlignmentCore.Traits.Evolvable`
- `PrismaticAiAlignmentCore.Traits.Interpretable`
- `PrismaticAiAlignmentCore.Traits.Measurable`
- `PrismaticAiAlignmentCore.Traits.Mycelializable`
- `PrismaticAiAlignmentCore.Traits.Observable`
- `PrismaticAiAlignmentCore.Traits.SafetyCheckable`
- `PrismaticAiAlignmentCore.Traits.Transparent`
- `PrismaticAiAlignmentCore.Traits.ValueAssessable`
- `PrismaticAiAlignmentCore.Traits.Verifiable`
<!-- /RDME:MODULE-INDEX -->
