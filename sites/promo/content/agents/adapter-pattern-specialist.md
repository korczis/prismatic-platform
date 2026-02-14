+++
title = "adapter-pattern-specialist"
weight = 16
[extra]
domain = "integration"
level = "L3"
description = "Integration adapter design for external systems and APIs"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "telemetry", "mycelial-network", "ecto"]
domain_normalized = "general"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 390
quality_score = 62
+++

## Overview

The [Adapter Pattern](@/glossary/adapter-pattern.md) Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Integration domain of the Prismatic Platform. This agent is responsible for designing, implementing, and maintaining adapter layers that connect the platform's internal systems to external APIs, third-party services, and legacy infrastructure. Every adapter follows the hexagonal architecture principle: business logic remains isolated from transport concerns, and external system details never leak into core domain models.

In a platform with 90 [umbrella application](@/glossary/umbrella-application.md)s and hundreds of external integration points, adapter consistency is not optional. The Adapter Pattern Specialist enforces standardized contract interfaces across all integration boundaries, ensuring that [protocol](@/glossary/protocol.md) buffers, REST clients, webhook receivers, and message queue consumers all conform to the same behavioral contract patterns. This includes proper error handling with `{:ok, _}` / `{:error, _}` tuples, [circuit breaker](@/glossary/circuit-breaker.md) integration, and retry semantics defined at the adapter boundary.

## Operational Domain

The Integration domain governs all boundary-crossing communication within the Prismatic ecosystem. This includes inbound data ingestion from [OSINT](@/glossary/osint.md) providers, outbound API calls to cloud services, event-driven synchronization between umbrella applications, and protocol translation for legacy system interoperability. The Adapter Pattern Specialist serves as the primary architect for these boundaries.

## Key Capabilities

- **Hexagonal adapter design** with strict port-and-adapter separation that prevents external system concerns from contaminating domain logic, enabling swap-in replacement of any external dependency
- **Contract-first interface specification** using [Elixir](@/glossary/elixir.md) behaviours and typespecs to define adapter contracts before implementation, ensuring compile-time verification of all integration points
- **Circuit breaker integration** with automatic fallback strategies, [connection pooling](@/glossary/connection-pooling.md), and [backpressure](@/glossary/backpressure.md) management for resilient external system communication
- **Protocol translation layers** that normalize data formats across REST, [GraphQL](@/glossary/graphql.md), gRPC, and message queue protocols into consistent internal representations
- **Adapter testing frameworks** providing mock adapters, contract test suites, and integration test harnesses that validate adapter behavior without requiring live external systems

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [anti-corruption-layer-specialist](@/agents/anti-corruption-layer-specialist.md) | Peer Specialist | Coordinates legacy system isolation patterns with adapter boundaries |
| [cross-domain-integration-orchestrator](@/agents/cross-domain-integration-orchestrator.md) | Strategic Partner | Routes cross-domain integration requests through proper adapter channels |
| [data-migration-architect](@/agents/data-migration-architect.md) | Data Consumer | Provides adapter interfaces for migration [data pipeline](@/glossary/data-pipeline.md)s |

## Enforcement

All adapter implementations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every adapter must pass contract verification tests, maintain zero compilation warnings, and include comprehensive typespecs. Adapters without proper error handling tuples or missing circuit breaker integration are rejected at the quality gate. No adapter ships without evidence that it handles all failure modes documented in the integration contract.
