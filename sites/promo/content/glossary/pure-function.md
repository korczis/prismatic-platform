+++
title = "Pure Function"
weight = 28
[extra]
category = "architecture"
description = "Function with no side effects whose output depends only on its inputs"
related_terms = ["immutability", "pattern-matching", "pipe-operator", "elixir", "property-based-testing"]
+++

## Definition

A pure function is a function that always produces the same output for the same inputs and has no observable side effects. Pure functions do not read or modify external state, perform I/O, or depend on mutable variables. They are the building blocks of functional programming, enabling equational reasoning, easy testing, safe parallelization, and reliable composition.

## Context in Prismatic

The Prismatic Platform enforces functional purity as a core design principle. Business logic in quality gates, security rating calculations, compliance assessments, and data transformations is implemented as pure functions. Side effects (database writes, API calls, file I/O) are pushed to system edges through the port/adapter pattern, keeping core domain logic pure and testable. The Elixir meta-rule -- "if the same solution could be written identically in Node.js, it's WRONG" -- drives developers toward idiomatic functional patterns.

## Key Characteristics

- **Deterministic**: Same inputs always produce the same output, enabling reliable testing and caching
- **No Side Effects**: Function execution does not modify external state, databases, or files
- **Composable**: Pure functions combine freely through pipes and higher-order functions

## Related Terms

- [Immutability](@/glossary/immutability.md) - Data property that enables function purity
- [Pattern Matching](@/glossary/pattern-matching.md) - Declarative input destructuring in pure functions
- [Pipe Operator](@/glossary/pipe-operator.md) - Composition operator chaining pure function calls
- [Property-Based Testing](@/glossary/property-based-testing.md) - Testing technique that exploits function purity

## See Also

- [Architecture](@/architecture/_index.md) - Functional design principles
- [Technologies](@/technologies/_index.md) - Elixir functional programming
