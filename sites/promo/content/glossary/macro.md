+++
title = "Macro"
weight = 40
[extra]
category = "technology"
description = "Elixir compile-time metaprogramming construct for code generation"
related_terms = ["elixir", "mix", "protocol", "behaviour", "pattern-matching", "pipe-operator"]
+++

## Definition

Macros in Elixir are compile-time constructs that receive abstract syntax tree (AST) fragments as arguments and return transformed AST that is injected into the calling module. They enable metaprogramming by generating code at compilation rather than runtime, allowing domain-specific languages, boilerplate elimination, and compile-time validation. Elixir's `quote/unquote` mechanism provides hygienic macro expansion. The language itself is largely built on macros, with constructs like `def`, `if`, and `|>` implemented as macros in the standard library.

## Context in Prismatic

Within the Prismatic Platform, macros are used judiciously following the OTP-first mandate that forbids magic macros except for boilerplate elimination. The adapter contract test macro (`use PrismaticStorage.AdapterContractTest`) generates standardized test suites for storage adapters. Protocol implementations, behaviour callbacks, and mix task definitions leverage macros for consistent patterns across the 89 umbrella applications. The platform's 6,652 `.ex` files benefit from macro-generated typespecs, telemetry instrumentation, and supervision boilerplate.

## Key Characteristics

- **Compile-Time Execution**: Macros run during compilation, generating code before the application starts
- **AST Manipulation**: Operates on Elixir's abstract syntax tree using `quote` and `unquote` primitives
- **Hygienic Expansion**: Variable scoping prevents macro-introduced names from leaking into caller context
- **Boilerplate Elimination**: Generates repetitive callback implementations, test suites, and struct definitions

## Related Terms

- [Elixir](@/glossary/elixir.md) - Language providing the macro system and AST manipulation primitives
- [Protocol](@/glossary/protocol.md) - Polymorphism mechanism that macros help implement across types
- [Behaviour](@/glossary/behaviour.md) - Callback contracts that macros can auto-implement
- [Pattern Matching](@/glossary/pattern-matching.md) - Core language feature used within macro-generated code
- [Mix](@/glossary/mix.md) - Build tool that orchestrates compilation triggering macro expansion

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
