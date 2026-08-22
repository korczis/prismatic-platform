# ADR-033: WMD Contestability Contract

**Status**: Accepted
**Date**: 2026-03-27
**Decision Makers**: korczis
**Tags**: contestability, wmd, epistemic, governance

## Context

Prismatic is a complex platform that produces decisions — risk scores, entity assessments, investigation verdicts, compliance recommendations. These decisions carry real consequences for real people.

The platform has extensive audit infrastructure (18-pillar doctrine, NCLB claim validation, epistemic verdict enforcement). This infrastructure is necessary but creates a specific danger: **audit presence without contestability creates a more dangerous system, not a safer one**, because:

1. **Complexity hides responsibility** — no single human can trace a decision through 142 apps, 1,091 agents, and multiple scoring pipelines to identify who is accountable
2. **Perceived legitimacy discourages contestation** — when a system has extensive quality gates, people assume its outputs are correct
3. **Audit infrastructure creates false safety** — "we have 18 pillars of enforcement" sounds rigorous but does not guarantee any individual decision can be meaningfully challenged

The existing `PrismaticIntelligence.Types.Decision` type has `hypotheses` and `reasoning_trace` but does NOT require:
- Explicit uncertainty (separate from confidence)
- Dissenting positions
- Evidence lineage traceability
- Named accountability for each decision

## Decision

Introduce a **minimal contestability contract** as a structural checkpoint: `Prismatic.Contestability.DecisionArtifact` + `Prismatic.Contestability.Validator`.

This is NOT:
- A replacement for the existing Decision type
- A new decision engine or pipeline
- A framework or extensibility layer
- A new doctrine pillar

This IS:
- A struct with enforced required fields that make contestability structurally unavoidable
- A pure-function validator that returns structured violations
- A checkpoint that any decision-producing module can adopt

## Rationale

### Why a contract, not a system

A system would require wiring, configuration, persistence, supervision. That's scope creep. A contract is just a struct and a validator — pure functions, no side effects, testable in isolation.

### Why these 10 fields

Each field maps to a specific failure mode from Cathy O'Neil's "Weapons of Math Destruction" framework:

| Field | Prevents |
|-------|----------|
| `claim` | Vague assertions without clear statements |
| `confidence` | Decisions without quantified certainty |
| `uncertainty` | False precision (confidence without acknowledged gaps) |
| `evidence_lineage` | Opaque scoring (no traceable basis) |
| `dissent` | Appeal impossibility (no counter-positions) |
| `alternative_hypotheses` | Feedback loop poisoning (single-path reasoning) |
| `accountability` | Responsibility dilution (no named producer) |
| `decision_context` | Scale-amplified harm (decisions without context) |
| `decision_id` | Audit without contestability (untraceable decisions) |
| `timestamp` | Temporal accountability |

### Why 7 validation checks

Each check is binary (pass/fail), maps to a WMD failure mode, and returns a structured violation. No advisory checks, no silent passes.

## Consequences

### Positive
- Any decision-producing module can wrap its output in a DecisionArtifact and validate it
- Validation failures are structured and actionable
- The contract is pure Elixir — no dependencies, no side effects, no configuration

### Negative
- Adoption is voluntary until integrated into specific pipelines
- Adding dissent requires producers to think about counter-positions (this is the point)

### What this intentionally does NOT do
- Does not integrate with any existing pipeline (that's the next step)
- Does not persist artifacts (persistence is a separate concern)
- Does not provide UI for contestation (UI is a separate concern)
- Does not replace PrismaticIntelligence.Types.Decision
- Does not add a new doctrine pillar

## Alternatives Considered

1. **Extend existing Decision type** — Rejected: would break existing consumers and mix decision-making with contestability enforcement
2. **New umbrella app** — Rejected: overkill for 2 modules and 2 test files
3. **Doctrine pillar** — Rejected: pillar enforcement is compile-time/CI; this is runtime decision validation
4. **Ecto schema with persistence** — Rejected: persistence adds coupling; start with pure structs first
