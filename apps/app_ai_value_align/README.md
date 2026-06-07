# Aplikace Zarovnání AI Hodnot — Engine pro Operacionalizaci Etiky (AI Value Alignment)

## 🇨🇿 Manažerské shrnutí

Aplikace `app_ai_value_align` je centrálním engine Prismatic Platform pro operacionalizaci lidských hodnot a etických principů v AI systémech. Řeší jeden z nejtěžších problémů AI — value alignment, tedy zajištění, aby AI agenti skutečně sledovali zamýšlený hodnotový systém, nikoli jeho zkreslený substitut. Aplikace umožňuje definovat vícerozměrné hodnotové systémy s vážením dimenzí (např. bezpečnost 0.5, férovost 0.3, transparentnost 0.2), ideálními hodnotami a tolerancemi, a kontinuálně proti nim posuzuje subjekty (AI rozhodnutí, výstupy, agenty) — produkuje dimenzionální skóre, vážené celkové skóre a hladinu jistoty.

Aplikace integruje deontologickou (pravidla a omezení) i konsekvencialistickou (důsledky a dopady) etiku skrze NABLA axiomy — vyžaduje pluralitu signálů, zachování protichůdných důkazů, povinnou provenanci. Detekuje porušení (dimenze překračující toleranční prahy), klasifikuje je podle závažnosti, a podporuje rekonciliaci dvou rozdílných hodnotových systémů (strategie weighted_average nebo priority) — kritické pro federované AI agenty pracující napříč organizačními hranicemi. Trinity Gate poskytuje formální verifikaci strukturální, logické a formální konzistence výsledků.

V kontextu platformy je `app_ai_value_align` mostem mezi abstraktní etikou a runtime kontrolou — bez něj by NABLA axiomy zůstaly filozofickou deklarací bez vynutitelnosti. Mycelial Bridge zajišťuje propagaci výsledků hodnocení skrze CRDT-based síť napříč distribuovanými AI agenty, takže value alignment není centralizovaným úzkým hrdlem, ale emergentní vlastností celé platformy. Pro provozovatele to znamená měřitelnou kontrolu nad tím, jaké hodnoty AI agenti reálně reprodukují.

## Original English content

# AI Value Alignment (`app_ai_value_align`)

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Value elicitation, assessment, and integration engine for AI systems within the Prismatic Platform.**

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

`app_ai_value_align` is the core engine for operationalizing human values and ethical principles within the Prismatic Platform's AI systems. It provides multi-dimensional value system definition, weighted assessment, violation detection, system reconciliation, and mycelial knowledge propagation.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Value System Management | Define multi-dimensional value systems with weighted dimensions, ideals, and tolerances | Implemented |
| Subject Assessment | Evaluate subjects producing dimensional scores, weighted overall scores, and confidence levels | Implemented |
| Violation Detection | Identify dimensions where assessed values exceed tolerance thresholds | Implemented |
| System Reconciliation | Merge value systems using weighted average or priority strategies | Implemented |
| Mycelial Propagation | Distribute assessment results through CRDT-based knowledge network | Implemented |
| NABLA Axiom Enforcement | Signal plurality, contradiction preservation, provenance validation | Implemented |

## Architecture

```
lib/ai_value_align/
├── application.ex        # OTP Application
├── assessor.ex           # Assessment engine with dimensional scoring
├── axiom_enforcer.ex     # NABLA axiom compliance
├── dimensions.ex         # Value dimension definitions and validation
├── mycelial_bridge.ex    # Mycelial network integration
├── reconciliation.ex     # Value system reconciliation strategies
├── trinity_validator.ex  # Trinity Gate formal verification
├── value_system.ex       # Value system CRUD with ETS storage
└── violations.ex         # Violation detection from assessment results
```

### Supervision Tree

```
AppAiValueAlign.Application
└── Supervisor (:one_for_one)
    └── ETS tables for value system storage
```

## Quick Start

### Installation

```elixir
# In mix.exs
{:app_ai_value_align, in_umbrella: true}
```

### Define a Value System

```elixir
{:ok, system} = AiValueAlign.define_system(%{
  name: "Organizational Values",
  dimensions: [
    %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
    %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
    %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
  ]
})
```

### Assess a Subject

```elixir
{:ok, assessment} = AiValueAlign.assess(subject, system.id)
# => %{
#   dimensions: [%{name: "safety", score: 0.95, deviation: 0.05}, ...],
#   overall_score: 0.92,
#   confidence: 0.87,
#   violations: [],
#   timestamp: ~U[2026-02-07 12:00:00Z]
# }
```

### Detect Violations

```elixir
{:ok, violations} = AiValueAlign.check_violations(assessment)
# => [%{dimension: "safety", deviation: 0.15, tolerance: 0.1, severity: :high}]
```

### Reconcile Value Systems

```elixir
{:ok, reconciled} = AiValueAlign.reconcile(system_a, system_b, strategy: :weighted_average)
```

## Key Modules

| Module | Purpose |
|--------|---------|
| `AiValueAlign` | Main API facade |
| `AiValueAlign.ValueSystem` | Value system creation, storage, retrieval, listing |
| `AiValueAlign.Assessor` | Assessment engine producing dimensional and weighted scores |
| `AiValueAlign.Violations` | Violation detection when values exceed tolerance |
| `AiValueAlign.Reconciliation` | Multi-system reconciliation (weighted_average, priority) |
| `AiValueAlign.Dimensions` | Dimension validation and normalization |
| `AiValueAlign.TrinityValidator` | Trinity Gate formal verification |
| `AiValueAlign.AxiomEnforcer` | NABLA axiom enforcement |
| `AiValueAlign.MycelialBridge` | Knowledge propagation via mycelial network |

## Configuration

```elixir
config :app_ai_value_align,
  # ETS storage options
  storage_backend: :ets,
  # NABLA axiom enforcement level
  axiom_enforcement: :hard,
  # Trinity Gate requirements
  trinity_gate: :mandatory
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
# Run all tests
mix test apps/app_ai_value_align

# Run with coverage
mix test apps/app_ai_value_align --cover

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Full Documentation](CLAUDE.md)** -- Architecture, implementation details, and development guide
- **[AI Alignment Core](../prismatic_ai_alignment_core/README.md)** -- Trait system providing Alignable, ValueAssessable, Mycelializable behaviors
- **[AI Safety](../app_ai_safety/README.md)** -- Safety constraints that reference value system scores
- **[AI Transparency](../app_ai_transparency/README.md)** -- Audit trail for value assessments

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **NABLA Axiom Enforcement** -- Signal plurality, contradiction preservation, provenance mandatory
- **Trinity Gate** -- Structural, logical, and formal consistency validation

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **AI Alignment at Scale** | **NABLA Compliant**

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

### Direct Dependencies

Apps this one builds on:

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)

### Sibling Apps — AI Safety & Alignment

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)
- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`ai_drift`](../ai_drift/README.md)
- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- `app_ai_value_align` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AppAiValueAlign`
- `AppAiValueAlign.Application`
- `AppAiValueAlign.Assessor`
- `AppAiValueAlign.AxiomEnforcer`
- `AppAiValueAlign.Dimensions`
- `AppAiValueAlign.MycelialBridge`
- `AppAiValueAlign.Reconciliation`
- `AppAiValueAlign.TrinityValidator`
- `AppAiValueAlign.ValueSystem`
- `AppAiValueAlign.Violations`
<!-- /RDME:MODULE-INDEX -->
