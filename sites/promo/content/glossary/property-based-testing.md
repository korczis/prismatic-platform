+++
title = "Property-Based Testing"
weight = 42
[extra]
category = "testing"
description = "Testing methodology that verifies properties hold for randomly generated inputs rather than hand-written examples, discovering edge cases that example-based tests miss."
related_terms = ["trinity-gate", "no-mercy", "qdp", "exunit"]
+++

## Definition

Property-based testing is a testing methodology where instead of writing individual test cases with specific inputs and expected outputs, the developer declares properties (invariants) that should hold for all valid inputs, and the testing framework generates hundreds or thousands of random inputs to verify those properties. When a property violation is found, the framework shrinks the failing input to the minimal reproducible case.

This approach discovers edge cases, boundary conditions, and unexpected interactions that hand-written example tests typically miss. It complements rather than replaces example-based testing.

## Context in Prismatic

The Prismatic Platform uses property-based testing (via StreamData) for verifying storage adapter contracts, serialization round-trips, and agent decision invariants. The platform's Quality Floor Guardian monitors property test coverage as part of its quality enforcement. The [Trinity Gate](@/glossary/trinity-gate.md) system's structural consistency layer uses property-based approaches to verify data structure invariants across the platform.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Generators** | Produce random valid inputs matching type constraints |
| **Properties** | Invariants that must hold for all generated inputs |
| **Shrinking** | Automatically minimizes failing cases to smallest reproducer |
| **Coverage** | Explores input space more thoroughly than examples |
| **StreamData** | Elixir property-based testing library |

## Related Terms

- [Trinity Gate](@/glossary/trinity-gate.md) - Verification using property-based approaches
- [No Mercy](@/glossary/no-mercy.md) - Doctrine mandating comprehensive testing
- [QDP](@/glossary/qdp.md) - Quality debt eliminated through property tests

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
