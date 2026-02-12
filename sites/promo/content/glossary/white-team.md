+++
title = "White Team"
weight = 23
[extra]
description = "Constructive verification team for formal proofs and contract validation"
category = "security"
related_terms = ["color-teams", "trinity-gate", "nabla-infinity", "sparkline", "purple-team"]
+++

## Definition

The White Team is a Color Team of 3 agents that proves systems hold through progressive verification methodology (levels L0-L5). It produces evidence artifacts without modifying target systems. All White Team output passes through the Trinity Gate before being accepted as verified, ensuring formal rigor across all verification activities.

## Context in Prismatic

Within the Prismatic Platform, White Team provides the constructive verification that complements Red Team's adversarial approach. Commanded by `white-verifier-commander` (L3), its specialists are `white-contract-validator` (L4 interface contract testing across behavior, protocol, and API boundaries) and `white-invariant-prover` (L4 property-based testing, formal Lean4 proofs, and fault injection analysis). White Team verification feeds into Purple Team closure decisions.

## Key Characteristics

- **Progressive Verification**: L0-L5 methodology from basic checks through formal mathematical proofs
- **Non-Destructive**: Produces evidence artifacts without modifying the target systems under verification
- **Trinity Gate Validated**: All output passes through 4-layer Trinity Gate before acceptance
- **Formal Proofs**: Uses Lean4 for mathematical proof construction alongside property-based testing

## Related Terms

- [Trinity Gate](@/glossary/trinity-gate.md) - Verification gate validating all White Team output
- [Purple Team](@/glossary/purple-team.md) - Consumes White Team proofs for closure decisions
- [Color Teams](@/glossary/color-teams.md) - Full overview of all six color team operations
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Axioms governing verification standards
- [Red Team](@/glossary/red-team.md) - Adversarial counterpart to White Team's constructive approach

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
