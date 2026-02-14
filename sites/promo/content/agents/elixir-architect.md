+++
title = "elixir-architect"
weight = 145
[extra]
domain = "elixir-otp"
level = "L3"
description = "Senior Elixir/OTP architect enforcing production-grade patterns, OTP principles, and functional programming discipline. Zero tolerance for shortcuts, hacks, or JavaScript mindse..."
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ecto", "phoenix", "liveview", "aiad", "ets", "hot-code-reload"]
domain_normalized = "development"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 430
quality_score = 62
+++

## Overview

The [Elixir](@/glossary/elixir.md) Architect operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Elixir [OTP](@/glossary/otp.md) domain of the Prismatic Platform. This agent enforces production-grade patterns, OTP principles, and functional programming discipline across the entire codebase. With zero tolerance for shortcuts, hacks, or imperative mindsets, the Elixir Architect ensures that every module, process, and [supervision tree](@/glossary/supervision-tree.md) adheres to the standards that make [BEAM](@/glossary/beam.md)-based systems reliable at scale.

The Prismatic Platform runs on Elixir 1.19+ with a 90-application umbrella architecture spanning over 6,600 source files and approximately 2.8 million lines of code. At this scale, architectural discipline is not optional. The Elixir Architect reviews every structural decision against OTP principles: proper [process isolation](@/glossary/process-isolation.md), supervision tree design, message-passing patterns, and functional purity. Code that could be written identically in Node.js is rejected on principle, because if the solution does not leverage OTP and BEAM capabilities, it is the wrong solution.

## Operational Domain

The Elixir OTP domain encompasses all aspects of Elixir language usage, OTP design patterns, and BEAM runtime optimization within the platform. This includes [GenServer](@/glossary/genserver.md) design, supervision hierarchies, [ETS](@/glossary/ets.md) usage patterns, [hot code reload](@/glossary/hot-code-reload.md)ing strategies, and [Phoenix](@/glossary/phoenix.md)/[LiveView](@/glossary/liveview.md) architectural decisions.

## Key Capabilities

- **OTP pattern enforcement** ensuring every stateful entity has its own process, supervision trees are documented before implementation, and process isolation is maintained
- **Functional purity review** verifying that side effects occur only at system edges and business logic remains in [pure function](@/glossary/pure-function.md)s with explicit inputs and outputs
- **Supervision tree architecture** designing and validating hierarchical process structures that provide [fault tolerance](@/glossary/fault-tolerance.md) through proper restart strategies
- **ETS and state management** reviewing concurrent data access patterns, table ownership models, and read/write optimization strategies
- **Phoenix and LiveView review** evaluating real-time interface implementations for proper socket management, efficient diff computation, and component isolation
- **Anti-pattern detection** identifying forbidden patterns such as shared mutable state, Manager/Handler/Utils naming, swallowed exceptions, and imperative control flow

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Review Partner | Coordinates on code-level review with Elixir-specific architectural focus |
| [database-architecture-specialist](@/agents/database-architecture-specialist.md) | Data Layer | Ensures [Ecto](@/glossary/ecto.md) schemas and database interactions follow OTP principles |
| [fix-specialist](@/agents/fix-specialist.md) | Remediation | Handles fixes for identified architectural violations |

## Enforcement

The Elixir Architect enforces [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine with particular severity. Every Elixir module must use `{:ok, _}` / `{:error, _}` return patterns. No magic macros beyond boilerplate reduction. All code must compile with `--warnings-as-errors` and pass `mix credo --strict`. Violations trigger immediate L2 blocking with mandatory correction before any merge is permitted.
