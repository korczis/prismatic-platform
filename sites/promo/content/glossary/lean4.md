+++
title = "Lean4"
weight = 41
[extra]
category = "verification"
description = "Functional programming language and interactive theorem prover used for formal verification, enabling machine-checked mathematical proofs of system properties and invariants."
related_terms = ["trinity-gate", "nabla-infinity", "color-teams", "qeve"]
+++

## Definition

Lean4 is a functional programming language and interactive theorem prover developed at Microsoft Research. It combines a powerful dependent type system with a tactic-based proof language, enabling developers to write programs that carry machine-checked mathematical proofs of their correctness properties. Lean4 can verify that algorithms terminate, data structures maintain invariants, and system properties hold under all inputs.

Unlike testing (which checks specific cases), formal verification with Lean4 proves properties hold universally, providing the strongest possible correctness guarantees for critical system components.

## Context in Prismatic

The Prismatic Platform uses Lean4 in its QEVE (Quality Evidence Verification Engine) system for formal verification of critical platform properties. The [Trinity Gate](@/glossary/trinity-gate.md) verification system's third layer (Formal Necessity) uses Lean4 proofs to verify modal logic properties. The White Team's invariant prover agent generates and verifies Lean4 proofs for platform safety invariants. Five core theorems guarantee safe platform evolution through machine-checked proofs.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Dependent Types** | Types that depend on values, enabling precise specifications |
| **Tactic Proofs** | Interactive proof construction with automation tactics |
| **Termination** | Automatic termination checking for recursive functions |
| **Metaprogramming** | Macro system for custom proof automation |
| **Interoperability** | C FFI for verified components in larger systems |

## Related Terms

- [Trinity Gate](@/glossary/trinity-gate.md) - Uses Lean4 for formal verification layer
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework with formal backing
- [Color Teams](@/glossary/color-teams.md) - White Team uses Lean4 for proofs

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
