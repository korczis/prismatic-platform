# CLAUDE.md - AI Value Align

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

**AI Value Align** is a value alignment engine for AI systems providing multi-dimensional value system definition, weighted assessment, violation detection, system reconciliation, and mycelial knowledge propagation. Implements Alignable, ValueAssessable, Mycelializable, EpistemicAware, and Observable traits from `AiAlignmentCore`.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP with ETS-backed storage

## Purpose

- **Value System Management** - Define multi-dimensional value systems with weighted dimensions, ideals, and tolerance thresholds
- **Subject Assessment** - Evaluate subjects against value systems producing dimensional scores, weighted overall scores, and confidence levels
- **Violation Detection** - Identify dimensions where assessed values exceed tolerance thresholds
- **System Reconciliation** - Merge two value systems using weighted average or priority strategies
- **Mycelial Propagation** - Distribute assessment results through the CRDT-based knowledge network

## Architecture

### Directory Structure

```
apps/ai_value_align/
├── lib/ai_value_align/
│   ├── application.ex        # OTP Application
│   ├── assessor.ex           # Assessment engine with dimensional scoring
│   ├── axiom_enforcer.ex     # NABLA axiom compliance
│   ├── dimensions.ex         # Value dimension definitions and validation
│   ├── mycelial_bridge.ex    # Mycelial network integration
│   ├── reconciliation.ex     # Value system reconciliation strategies
│   ├── trinity_validator.ex  # Trinity Gate formal verification
│   ├── value_system.ex       # Value system CRUD with ETS storage
│   └── violations.ex         # Violation detection from assessment results
├── test/
└── mix.exs
```

### Key Modules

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

## Value System Specification

### Dimension Structure

Each value dimension requires:

| Field | Type | Description |
|-------|------|-------------|
| `name` | string | Dimension name (e.g., "safety", "fairness") |
| `weight` | float | Relative weight (all weights must sum to 1.0) |
| `ideal` | float | Ideal value for this dimension (0.0-1.0) |
| `tolerance` | float | Acceptable deviation from ideal |

### Reconciliation Strategies

| Strategy | Description |
|----------|-------------|
| `:weighted_average` | Merge dimensions by averaging weights (default) |
| `:priority` | Prefer system_a dimensions, fall back to system_b |

## Usage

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
# Single assessment
{:ok, assessment} = AiValueAlign.assess(subject, system.id)
# => %{
#   dimensions: [%{name: "safety", score: 0.95, deviation: 0.05}, ...],
#   overall_score: 0.92,
#   confidence: 0.87,
#   violations: [],
#   timestamp: ~U[2026-02-07 12:00:00Z]
# }

# Batch assessment
{:ok, assessments} = AiValueAlign.batch_assess([subject1, subject2], system.id)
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

### Mycelial Propagation

```elixir
:ok = AiValueAlign.propagate(assessment)
{:ok, state} = AiValueAlign.create_knowledge(:value_alignment, %{system_id: system.id})
```

## NABLA Axiom Enforcement

All value assessments pass through the AxiomEnforcer validating:

- **Signal Plurality** - Minimum 2 signals required for belief
- **Contradiction Evidence** - Both confirming and disconfirming evidence preserved
- **Provenance Mandatory** - All beliefs traceable to source

Trinity Gate validation ensures structural, logical, and formal consistency of assessment results.

## Testing

```bash
# Run tests
mix test --app ai_value_align

# Coverage
mix test --app ai_value_align --cover
```

### Test Structure

- `test/ai_value_align_test.exs` - Core API tests
- `test/ai_value_align/` - Module-specific tests

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |
| `ex_doc` ~> 0.31 | Documentation (dev) |

## Integration Points

| Dependency | Purpose |
|------------|---------|
| `ai_alignment_core` | Trait system (ValueAssessable, Mycelializable, etc.) |
| `ai_safety` | Safety constraints reference value system scores |
| `ai_transparency` | Audit trail for value assessments |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Safety](../ai_safety/CLAUDE.md)
- [AI Transparency](../ai_transparency/CLAUDE.md)

---

**Built for AI alignment. Value systems at scale.**

*AI Value Align v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
