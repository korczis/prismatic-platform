+++
title = "Pipe Operator"
weight = 13
[extra]
category = "technology"
description = "Elixir operator (|>) passing the result of one expression as the first argument to the next"
related_terms = ["elixir", "pure-function", "pattern-matching", "immutability", "data-pipeline"]
+++

## Definition

The pipe operator (`|>`) is an Elixir syntactic feature that passes the result of the expression on its left as the first argument to the function on its right. It transforms deeply nested function calls into readable, top-to-bottom data transformation pipelines. The pipe operator encourages small, composable functions and makes data flow explicit, embodying the functional programming principle of transformation over mutation.

## Context in Prismatic

The pipe operator is the dominant code style across the Prismatic Platform's 6,652 source files. Quality gate pipelines chain validation steps: `code |> compile_check() |> credo_check() |> dialyzer_check() |> typespec_check()`. Data transformation in storage adapters, OSINT processing, and security rating calculations all use pipe chains. The platform's Credo configuration enforces consistent pipe operator usage as part of the zero-violation quality standard.

## Key Characteristics

- **Left-to-Right Readability**: Data flows visually from top to bottom through transformation steps
- **Composability**: Small functions combine into complex pipelines without intermediate variables
- **Refactoring Ease**: Adding, removing, or reordering pipeline stages requires minimal code changes

## Related Terms

- [Elixir](@/glossary/elixir.md) - Language providing the pipe operator
- [Pure Function](@/glossary/pure-function.md) - Functions composed through pipe chains
- [Pattern Matching](@/glossary/pattern-matching.md) - Complementary technique for handling pipeline outputs
- [Data Pipeline](@/glossary/data-pipeline.md) - Architectural pattern embodied by pipe operator usage

## See Also

- [Technologies](@/technologies/_index.md) - Elixir language features
- [Architecture](@/architecture/_index.md) - Pipeline-oriented design
