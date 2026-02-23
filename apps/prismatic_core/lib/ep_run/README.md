# ep_run/ - Epistemic Reasoning Run

Data structures for the Epistemic Processing (EP) pipeline -- the platform's formal reasoning engine that produces structured, auditable claims from evidence.

## Modules

| Module | Purpose |
|--------|---------|
| `ep_run.ex` | Main `EpRun` struct -- represents a complete epistemic reasoning session |
| `claim.ex` | `Claim.V1` -- versioned claim with confidence scoring and source tracking |
| `artifact.ex` | Evidence artifacts attached to reasoning runs |
| `error.ex` | Structured error types for the EP pipeline |
| `event.ex` | Lifecycle events emitted during reasoning |
| `guards.ex` | Compile-time guard macros (e.g., `is_ratio/1` for 0.0..1.0 validation) |
| `ir.ex` | Intermediate Representation for the reasoning graph |
| `metrics.ex` | Performance and quality metrics for EP runs |
| `nabla_score.ex` | NABLA confidence scoring integration |

## Design Principles

- **Versioned data structures**: `Claim.V1` uses smart constructors (`new/1`) ensuring invariants at creation time
- **Immutable**: All structs use `@enforce_keys` for mandatory fields
- **Guard-based validation**: `EpRun.Guards` provides compile-time type guards (`is_ratio/1`, etc.)
- **Standalone**: Zero dependencies on other `prismatic_core` modules -- can be used independently

## Smart Constructor Pattern

```elixir
# Claims enforce invariants at creation
{:ok, claim} = Claim.V1.new(%{
  id: "claim-001",
  statement: "Target entity is high-risk",
  confidence: 0.87,
  sources: ["registry-check", "sanctions-scan"]
})
# confidence must be in [0.0, 1.0], id/statement must be non-empty strings
```

## Relevance to AI Drift

EP runs produce the evidence chains and confidence scores that feed into drift detection. The `nabla_score.ex` module connects epistemic confidence to the NABLA framework's uncertainty quantification.
