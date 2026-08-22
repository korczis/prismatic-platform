# ADR-033: WMD Contestability Foundation

**Status**: Accepted
**Date**: 2026-03-27
**Context**: Prismatic Intelligence Engine
**Deciders**: korczis

## Context

Prismatic produces decisions through multi-agent orchestration, evidence aggregation,
and confidence scoring. The existing `PrismaticIntelligence` app provides typed
decisions with hypotheses, reasoning traces, and evaluation feedback.

However, the current architecture lacks structural mechanisms to ensure decisions
remain **contestable** — that they can be challenged, their assumptions inspected,
their accountability traced, and their conclusions re-evaluated.

This gap maps directly to the failure patterns described in Cathy O'Neil's
*Weapons of Math Destruction*: systems that produce authoritative-looking outputs
while lacking mechanisms for the outputs to be challenged by those affected.

The risk is not that Prismatic is a "bad model" — it's that Prismatic's
multi-layered architecture makes flawed decisions *more convincing*, not less,
because they come wrapped in evidence chains, confidence scores, and audit trails.

## Decision

Introduce a minimal **WMD Contestability Foundation** in `PrismaticIntelligence`:

1. A `ContestabilityEnvelope` struct that wraps decision metadata with
   contestability-specific fields (assumptions, uncertainty, accountability,
   dissent, appeal path)

2. A `ContestabilityContract` validation module that checks whether a decision
   artifact meets minimum contestability requirements

3. A foundation document (`docs/epistemics/wmd-foundation.md`) defining 8 WMD
   failure modes and their Prismatic-specific manifestations

**Scope boundary**: This ADR covers only the type definitions and validation logic.
It does NOT cover integration with the existing Decision pipeline, UI changes,
new agents, or platform-wide enforcement.

## Rationale

### Why now
The existing `Decision` type has `confidence`, `reasoning_trace`, and
`evidence_summary` — all audit-oriented. None of these fields structurally
require or enable contestability. Adding contestability after the Decision
type is widely consumed would be harder than seeding it now.

### Why in PrismaticIntelligence
This is where decisions are typed and produced. The contestability contract
belongs next to the decision type, not in a separate app.

### Why a validation contract (not a new type)
The existing `Decision` struct should not be replaced. The contestability
envelope is a companion structure that can be attached to any decision.
The contract validates that the envelope is populated, not that the decision
itself is restructured.

### Alternatives considered

1. **Extend Decision struct directly** — Rejected because it would break
   existing consumers and mix concerns (decision-making vs. contestability)

2. **New umbrella app** — Rejected because the code surface is too small
   (2 modules, ~200 lines) to justify a new app

3. **Add to epistemic system** — Rejected because the epistemic system
   (`Prismatic.Epistemic`) handles evidence verification, not decision
   contestability. Different concern.

4. **Do nothing, add later** — Rejected because decisions are being produced
   now without contestability guarantees. The longer we wait, the more
   decisions accumulate without this metadata.

## Consequences

### Positive
- Decisions can be validated for contestability before being marked final
- 8 WMD failure modes are documented with Prismatic-specific manifestations
- Minimal code surface — easy to maintain, hard to misuse
- Foundation for future dissent agents, appeal mechanisms, feedback loop detection

### Negative
- Adds a validation step that must be opted into (not enforced by default)
- Contestability fields require human input (accountable_party, assumptions)
  that may be left empty without enforcement
- Does not solve the full WMD problem — only seeds structural resistance

### Neutral
- No performance impact (validation is on-demand, not in hot path)
- No database changes
- No UI changes
- No changes to existing Decision pipeline

## Implementation

Files created:
- `docs/epistemics/wmd-foundation.md` — 8 failure modes and design rationale
- `docs/adrs/ADR-0085-wmd-contestability-foundation.md` — this document
- `apps/prismatic_intelligence/lib/prismatic_intelligence/wmd/contestability_envelope.ex`
- `apps/prismatic_intelligence/lib/prismatic_intelligence/wmd/contestability_contract.ex`
- `apps/prismatic_intelligence/test/prismatic_intelligence/wmd/contestability_contract_test.exs`

## References

- O'Neil, Cathy. *Weapons of Math Destruction*. Crown, 2016.
- Epistemic Charter: `docs/epistemic/epistemic_charter.md`
- Decision type: `apps/prismatic_intelligence/lib/prismatic_intelligence/types/decision.ex`
