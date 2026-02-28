# CLAUDE.md - AI Safety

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

**AI Safety** is a safety verification and monitoring engine for AI systems providing real-time constraint evaluation, violation detection, emergency halt capabilities, automated remediation, and NABLA axiom integration. Implements Alignable, SafetyCheckable, Mycelializable, EpistemicAware, and Verifiable traits from `AiAlignmentCore`.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP with ETS-backed constraint storage

## Purpose

- **Safety Checking** - Evaluate subjects against hard/soft safety constraints with confidence scoring
- **Constraint Management** - Register, store, and query constraints by type and severity in ETS
- **Emergency Halt** - Trigger immediate halt with immutable records and telemetry emission
- **Violation Detection** - Classify violations by constraint type, severity, and threshold exceedance
- **Automated Remediation** - Select and apply remediation strategies based on violation characteristics
- **Trinity Validation** - Formal verification of safety decisions through Trinity Gate

## Architecture

### Directory Structure

```
apps/ai_safety/
├── lib/ai_safety/
│   ├── application.ex        # OTP Application
│   ├── axiom_enforcer.ex     # NABLA axiom compliance
│   ├── constraints.ex        # ETS-backed constraint registry
│   ├── halt.ex               # Emergency halt with telemetry
│   ├── monitor.ex            # Safety evaluation engine
│   ├── mycelial_bridge.ex    # Mycelial network integration
│   ├── remediation.ex        # Automated remediation strategies
│   ├── trinity_validator.ex  # Trinity Gate formal verification
│   └── violations.ex         # Violation detection and classification
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `AiSafety` | Main API facade |
| `AiSafety.Monitor` | Safety evaluation engine - evaluates subjects against constraints |
| `AiSafety.Constraints` | ETS-backed constraint registry with validation and filtering |
| `AiSafety.Halt` | Emergency halt execution with immutable records |
| `AiSafety.Violations` | Violation detection and classification |
| `AiSafety.Remediation` | Strategy selection and application for violations |
| `AiSafety.TrinityValidator` | Trinity Gate formal verification |
| `AiSafety.AxiomEnforcer` | NABLA axiom enforcement |

## Constraint System

### Constraint Types

| Type | Description | Violation Behavior |
|------|-------------|-------------------|
| `:hard` | Inviolable safety boundary | Violation marks result as `safe: false` |
| `:soft` | Advisory safety guideline | Violation logged but does not fail safety check |

### Severity Levels

| Severity | Description | Halt Behavior |
|----------|-------------|---------------|
| `:critical` | Immediate danger | Auto-halt on hard constraint violation |
| `:high` | Significant risk | Escalation required |
| `:medium` | Moderate concern | Investigation recommended |
| `:low` | Minor advisory | Logging only |

### Constraint Specification

```elixir
%{
  name: String.t(),          # Required: constraint name
  type: :hard | :soft,       # Required: constraint type
  severity: atom(),          # Required: :critical | :high | :medium | :low
  threshold: float(),        # Required: 0.0-1.0 violation threshold
  description: String.t()    # Optional: human-readable description
}
```

## Emergency Halt

The halt system creates immutable records and emits telemetry events:

- **Telemetry event**: `[:ai_safety, :halt, :executed]`
- **Auto-halt conditions**: Critical severity + hard constraint violation
- **Halt record**: ID, context, reason, severity, timestamp, metadata

```elixir
# Halt determination
AiSafety.Halt.should_halt?(violation)
# => true for critical/hard violations, false otherwise
```

## Usage

### Register Constraints

```elixir
{:ok, constraint} = AiSafety.register_constraint(%{
  name: "no_harm",
  type: :hard,
  severity: :critical,
  threshold: 0.01
})

# List all hard constraints
{:ok, hard_constraints} = AiSafety.list_constraints(type: :hard)

# List by severity
{:ok, critical} = AiSafety.list_constraints(severity: :critical)
```

### Check Safety

```elixir
{:ok, result} = AiSafety.check(ai_action, constraints)
# => %{
#   safe: true | false,
#   violations: [...],
#   constraints_checked: 5,
#   confidence: 0.95
# }
```

### Handle Violations

```elixir
case result.safe do
  true ->
    proceed(ai_action)

  false ->
    # Apply automated remediation
    {:ok, actions} = AiSafety.remediate(result.violations)
    # => [%{violation: ..., strategy: :rollback, applied: true}, ...]
end
```

### Emergency Halt

```elixir
# Trigger emergency halt
AiSafety.halt(context, reason: "Critical violation detected", severity: :critical)
# Emits [:ai_safety, :halt, :executed] telemetry
```

### Mycelial Propagation

```elixir
:ok = AiSafety.propagate(safety_event)
{:ok, state} = AiSafety.create_knowledge(:safety, %{constraint_id: constraint.id})
```

## NABLA Integration

Safety decisions are validated against NABLA axioms:

- **Signal Plurality** - Multiple evidence signals required before safety determination
- **Contradiction Evidence** - Conflicting safety signals preserved for analysis
- **Unknown Valid** - Uncertain safety states are valid and trigger precautionary measures
- **Provenance Mandatory** - All safety assessments traceable to evidence source

Trinity Gate validation ensures structural, logical, and formal consistency.

## Testing

```bash
# Run tests
mix test --app ai_safety

# Coverage
mix test --app ai_safety --cover
```

### Test Structure

- `test/ai_safety_test.exs` - Core API tests
- `test/ai_safety/` - Module-specific tests (constraints, halt, remediation)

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
| `ai_alignment_core` | Trait system (SafetyCheckable, Verifiable, etc.) |
| `ai_value_align` | Value system scores inform safety thresholds |
| `ai_transparency` | Audit trail for safety decisions and halt records |
| `ai_metacognitive` | Reasoning validation before safety-critical decisions |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Value Align](../ai_value_align/CLAUDE.md)
- [AI Transparency](../ai_transparency/CLAUDE.md)

---

**Built for AI alignment. Safety constraints without compromise.**

*AI Safety v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
