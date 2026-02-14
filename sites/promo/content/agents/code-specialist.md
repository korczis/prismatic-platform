+++
title = "code-specialist"
weight = 87
[extra]
domain = "development"
level = "L3"
description = "Intelligent code generation with multi-phase requirement refinement, automated quality assurance, and genetic quality patterns"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ecto", "phoenix", "liveview", "aiad", "ets", "hot-code-reload"]
domain_normalized = "development"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Code Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Development domain of the Prismatic Platform. This agent provides intelligent code generation with multi-phase requirement refinement, producing production-ready [Elixir](@/glossary/elixir.md) code that follows [OTP](@/glossary/otp.md) conventions, functional programming best practices, and the platform's established quality patterns. Every generated code artifact includes comprehensive typespecs, proper error handling with `{:ok, _}` / `{:error, _}` tuples, and accompanying test suites.

Code generation in the Prismatic ecosystem is not template-based copy-paste. The Code Specialist implements a multi-phase refinement process: first analyzing the requirement to identify the appropriate OTP pattern ([GenServer](@/glossary/genserver.md), [Supervisor](@/glossary/supervisor.md), Task, Agent), then generating the implementation with proper [supervision tree](@/glossary/supervision-tree.md) integration, then producing property-based tests that verify behavioral correctness, and finally validating the output against [quality gates](@/glossary/quality-gates.md) including [Credo](@/glossary/credo.md), [Dialyzer](@/glossary/dialyzer.md), and compilation with warnings-as-errors. The generated code is indistinguishable from hand-written expert Elixir.

## Operational Domain

The Development domain covers all code creation, modification, and maintenance activities within the Prismatic Platform. The Code Specialist serves as the primary code generation engine, working alongside the database specialist for schema-related code and the documentation specialist for inline documentation. This agent ensures that all generated code meets the platform's meta-rule: it could not be written identically in Node.js.

## Key Capabilities

- **OTP-native code generation** producing GenServers, Supervisors, and process architectures that leverage [BEAM](@/glossary/beam.md) concurrency primitives, proper supervision strategies, and fault-tolerant design patterns
- **Multi-phase requirement refinement** that clarifies ambiguous requirements through structured analysis before generating code, preventing rework from misunderstood specifications
- **Comprehensive test generation** including unit tests, integration tests, and property-based tests using StreamData, ensuring generated code has complete coverage from the moment of creation
- **Genetic quality pattern application** using platform-evolved quality patterns including [CASCADE pattern](@/glossary/cascade-pattern.md)s for common issues like type mismatch, dead code, and empty check elimination
- **Safe refactoring execution** with three-stage verification: pre-refactor snapshot, incremental transformation with intermediate validation, and post-refactor [regression test](@/glossary/regression-test.md)ing with rollback capability
- **[Typespec](@/glossary/typespec.md) and documentation generation** producing complete `@spec` annotations and `@doc` strings for every public function, maintaining the platform's 100% typespec coverage standard

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [database-specialist](@/agents/database-specialist.md) | Schema Partner | Coordinates on database-related code including [Ecto](@/glossary/ecto.md) schemas and migrations |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Quality Reviewer | Reviews generated code for pattern compliance and quality standards |
| [explain-specialist](@/agents/explain-specialist.md) | Documentation Partner | Provides code explanation and documentation for generated artifacts |

## Enforcement

All code generation operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Generated code must compile with zero warnings, pass Credo strict mode, include complete typespecs, and have accompanying tests with full coverage. No generated code may contain stubs, mocks, placeholders, TODOs, or FIXMEs. Every artifact is production-ready from the moment of creation, with no deferred quality work permitted.
