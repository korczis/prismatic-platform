+++
title = "White Team"
weight = 23
[extra]
description = "Constructive verification team for formal proofs and contract validation"
category = "security"
related_terms = ["color-teams", "trinity-gate", "nabla-infinity", "sparkline"]
+++

## Definition

The White Team is a Color Team of 3 agents that proves systems hold through progressive verification methodology (levels L0-L5). It produces evidence artifacts without modifying target systems. All White Team output passes through the Trinity Gate before being accepted as verified.

## Context

Within the Prismatic Platform, White Team provides the constructive verification that complements Red Team's adversarial approach. Commanded by `white-verifier-commander` (L3), its specialists are `white-contract-validator` (L4 interface contract testing across behavior, protocol, and API boundaries) and `white-invariant-prover` (L4 property-based testing, formal Lean4 proofs, and fault injection analysis). White Team verification feeds into Purple Team closure decisions.

## See Also

- [Trinity Gate](/glossary/trinity-gate/) - Verification gate for White Team output
- [Color Teams](/glossary/color-teams/) - Full team overview
- [Purple Team](/glossary/purple-team/) - Consumes White Team proofs for closure
- [NABLA Infinity](/glossary/nabla-infinity/) - Axioms governing verification standards
