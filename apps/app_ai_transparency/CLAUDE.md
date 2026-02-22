# CLAUDE.md - AI Transparency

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

**AI Transparency** is a transparency and accountability engine for AI systems providing data provenance tracking, decision audit trails, transparency reporting, and metric computation. Implements Alignable, Transparent, Observable, and Configurable traits from `AiAlignmentCore`.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP with ETS-backed storage

## Purpose

- **Data Provenance** - Track data lineage including sources, transformations, and entity relationships
- **Decision Audit** - Maintain immutable audit trails for all AI decisions with reasoning, inputs, outputs, and confidence
- **Transparency Reporting** - Generate comprehensive transparency reports for entities or time periods
- **Metric Computation** - Compute transparency metrics (coverage, completeness, audit depth)
- **Mycelial Propagation** - Distribute transparency events through the knowledge network

## Architecture

### Directory Structure

```
apps/ai_transparency/
├── lib/ai_transparency/
│   ├── application.ex        # OTP Application
│   ├── axiom_enforcer.ex     # NABLA axiom compliance
│   ├── data_provenance.ex    # Data lineage tracking and retrieval
│   ├── decision_audit.ex     # Immutable decision audit trail
│   ├── metrics.ex            # Transparency metric computation
│   ├── mycelial_bridge.ex    # Mycelial network integration
│   ├── reporting.ex          # Transparency report generation
│   └── tracker.ex            # Core tracking engine
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `AiTransparency` | Main API facade |
| `AiTransparency.DataProvenance` | Data lineage tracking - source, transformations, entity mapping |
| `AiTransparency.DecisionAudit` | Immutable decision audit trail - log, list, filter |
| `AiTransparency.Reporting` | Transparency report generation for entities/periods |
| `AiTransparency.Metrics` | Transparency metric computation |
| `AiTransparency.Tracker` | Core tracking engine coordinating provenance and audit |
| `AiTransparency.AxiomEnforcer` | NABLA axiom enforcement |
| `AiTransparency.MycelialBridge` | Knowledge propagation via mycelial network |

## Data Provenance

### Provenance Record Structure

```elixir
%{
  entity_id: String.t(),            # Unique entity identifier
  source: atom() | String.t(),     # Data source (e.g., :sensor_array, :database)
  transformations: [                # Ordered list of applied transformations
    %{type: atom(), params: map(), timestamp: DateTime.t()}
  ],
  lineage: map(),                   # Parent-child entity relationships
  created_at: DateTime.t(),
  updated_at: DateTime.t()
}
```

### Supported Operations

| Operation | Function | Description |
|-----------|----------|-------------|
| Track | `track_data/1` | Record provenance for a new entity |
| Retrieve | `get_provenance/1` | Look up provenance by entity_id |

## Decision Audit Trail

### Audit Entry Structure

```elixir
%{
  decision_id: String.t(),     # Unique decision identifier
  system_id: String.t(),       # AI system that made the decision
  action: atom(),              # Action taken (:approve, :deny, :escalate, etc.)
  reasoning: String.t(),       # Human-readable reasoning explanation
  inputs: map(),               # Input data used for the decision
  outputs: map(),              # Decision outputs/results
  confidence: float(),         # Confidence level (0.0-1.0)
  timestamp: DateTime.t()
}
```

### Filtering Options

| Filter | Type | Description |
|--------|------|-------------|
| `:system_id` | string | Filter by AI system |
| `:action` | atom | Filter by action type |
| `:from` | DateTime | Start of time range |
| `:to` | DateTime | End of time range |

## Usage

### Track Data Provenance

```elixir
{:ok, record} = AiTransparency.track_data(%{
  entity_id: "dataset_v1",
  source: :sensor_array,
  transformations: [
    %{type: :normalize, params: %{method: :min_max}},
    %{type: :filter, params: %{threshold: 0.5}}
  ]
})

# Retrieve provenance
{:ok, provenance} = AiTransparency.get_provenance("dataset_v1")
```

### Audit a Decision

```elixir
{:ok, entry} = AiTransparency.audit_decision(%{
  decision_id: "dec_001",
  system_id: "recommender_v2",
  action: :approve,
  reasoning: "Score exceeds threshold",
  inputs: %{score: 0.95, user_id: "u123"},
  outputs: %{approved: true, risk_level: :low},
  confidence: 0.92
})

# List decisions for a system
{:ok, decisions} = AiTransparency.list_decisions(system_id: "recommender_v2")
```

### Generate Transparency Report

```elixir
{:ok, report} = AiTransparency.generate_report(%{
  entity_id: "model_v1",
  period: :last_30_days,
  format: :detailed
})
# => %{
#   entity_id: "model_v1",
#   decision_count: 1523,
#   provenance_records: 45,
#   compliance_status: :compliant,
#   metrics: %{...},
#   generated_at: ~U[...]
# }
```

### Compute Transparency Metrics

```elixir
{:ok, metrics} = AiTransparency.compute_metrics(%{entity_id: "model_v1"})
# => %{
#   provenance_coverage: 0.95,
#   audit_completeness: 0.98,
#   decision_explainability: 0.87,
#   timestamp: ~U[...]
# }
```

### Mycelial Propagation

```elixir
:ok = AiTransparency.propagate(transparency_event)
{:ok, state} = AiTransparency.create_knowledge(:transparency, %{entity_id: "model_v1"})
```

## NABLA Axiom Enforcement

Transparency operations enforce NABLA axioms:

- **Provenance Mandatory** - All data and decisions must have traceable provenance
- **Signal Plurality** - Multiple evidence sources for transparency claims
- **Time Decay** - Timestamps mandatory on all records for temporal context

## Testing

```bash
# Run tests
mix test --app ai_transparency

# Coverage
mix test --app ai_transparency --cover
```

### Test Structure

- `test/ai_transparency_test.exs` - Core API tests
- `test/ai_transparency/` - Module-specific tests (provenance, audit, reporting)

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
| `ai_alignment_core` | Trait system (Transparent, Observable, Configurable) |
| `ai_safety` | Audit trail for safety decisions and halt records |
| `ai_interpretability` | Provenance for model explanations |
| `ai_value_align` | Audit trail for value assessments |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Interpretability](../ai_interpretability/CLAUDE.md)
- [AI Safety](../ai_safety/CLAUDE.md)

---

**Built for AI alignment. Full accountability and provenance tracking.**

*AI Transparency v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
