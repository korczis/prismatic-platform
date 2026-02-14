+++
title = "anti-corruption-layer-specialist"
weight = 33
[extra]
domain = "integration"
level = "L3"
description = "Legacy system isolation through anti-corruption layers"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "telemetry", "mycelial-network", "ecto"]
domain_normalized = "general"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 395
quality_score = 62
+++

## Overview

The Anti-Corruption Layer Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Integration domain of the Prismatic Platform. This agent designs and maintains protective boundaries between the platform's clean domain models and external or legacy systems whose data structures, naming conventions, and semantic assumptions would otherwise contaminate the core architecture. The anti-corruption layer pattern ensures that integration with imperfect external systems never degrades internal code quality.

Legacy system integration is one of the most persistent sources of technical debt in enterprise software. Without deliberate boundary management, foreign concepts leak into domain models, naming inconsistencies propagate through codebases, and external system limitations become permanent constraints on internal design. The Anti-Corruption Layer Specialist prevents this by establishing translation layers that map between external representations and internal domain language, keeping the Prismatic Platform's [Elixir](@/glossary/elixir.md) codebase free from external contamination.

## Operational Domain

The Integration domain handles all boundary-crossing concerns within the Prismatic ecosystem. The Anti-Corruption Layer Specialist focuses specifically on the defensive aspect of integration, ensuring that external system quirks, legacy data formats, and non-standard protocols are normalized before they reach internal consumers. This agent works at the perimeter where clean architecture meets messy reality.

## Key Capabilities

- **Domain model protection** through translation layers that convert external data representations into internal domain structures, preventing foreign concepts from leaking into core business logic
- **Semantic mapping management** maintaining bidirectional translation dictionaries between external system terminology and Prismatic domain language, with versioned mapping histories for audit purposes
- **Legacy [protocol](@/glossary/protocol.md) normalization** that wraps outdated communication patterns like SOAP, FTP, or proprietary binary protocols behind modern Elixir [behaviour](@/glossary/behaviour.md)-based interfaces
- **Boundary validation enforcement** with strict input validation at every anti-corruption layer entry point, rejecting malformed or semantically invalid data before it enters the domain
- **Migration path planning** that identifies opportunities to gradually reduce anti-corruption layer complexity as legacy systems are modernized or replaced

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [adapter-pattern-specialist](@/agents/adapter-pattern-specialist.md) | Implementation Partner | Implements [adapter pattern](@/glossary/adapter-pattern.md)s within anti-corruption layer boundaries |
| [cross-domain-integration-orchestrator](@/agents/cross-domain-integration-orchestrator.md) | Integration Authority | Coordinates anti-corruption requirements across domain boundaries |
| [data-migration-architect](@/agents/data-migration-architect.md) | Migration Planner | Plans data migration strategies that respect anti-corruption boundaries |

## Enforcement

All anti-corruption layer operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No external data structure may pass through an anti-corruption boundary without explicit transformation to internal domain types. Direct usage of external system models in core business logic is a quality gate violation that blocks deployment. Every translation mapping must have comprehensive test coverage validating both directions of conversion.
