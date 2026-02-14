+++
title = "API Design Specialist Agent"
weight = 34
[extra]
domain = "primary"
level = "L3"
description = "The API Design Specialist agent provides rest/graphql api architecture, versioning, and best"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "no-mercy", "liveview"]
domain_normalized = "primary"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 405
quality_score = 62
+++

## Overview

The API Design Specialist Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Primary domain of the Prismatic Platform. This agent provides expert guidance on REST and [GraphQL](@/glossary/graphql.md) API architecture, endpoint design, versioning strategies, and documentation standards. Every public-facing API surface in the Prismatic ecosystem passes through this agent's review process to ensure consistency, discoverability, and long-term maintainability.

API design in the Prismatic Platform is not merely about exposing functions over HTTP. The platform's auto-introspecting REST gateway at [Prismatic API](@/glossary/prismatic-api.md) automatically discovers facade modules and generates [OpenAPI](@/glossary/openapi.md) 3.0 specifications. The API Design Specialist ensures that the underlying module structures, function signatures, and [typespec](@/glossary/typespec.md) annotations are optimized for this auto-discovery process, producing clean and well-documented API surfaces without manual specification writing.

## Operational Domain

The Primary domain encompasses core platform functionality with direct user-facing impact. The API Design Specialist focuses on the contract between the platform and its consumers, whether those are external clients, frontend [LiveView](@/glossary/liveview.md) dashboards, or inter-service communication channels. This agent ensures API surfaces are consistent, versioned, and backward-compatible.

## Key Capabilities

- **REST endpoint architecture** with resource-oriented design, proper HTTP method semantics, standard status codes, and pagination patterns that follow OpenAPI 3.0 conventions
- **GraphQL schema design** with careful type system planning, resolver optimization, DataLoader integration for N+1 prevention, and field-level authorization controls
- **API versioning strategy** implementing URL-based and header-based versioning with clear deprecation timelines, migration guides, and backward compatibility guarantees for existing consumers
- **Auto-introspection optimization** ensuring [Elixir](@/glossary/elixir.md) module structures, function arities, and typespec annotations produce clean auto-generated API documentation through the Prismatic API scanner
- **[Rate limiting](@/glossary/rate-limiting.md) and authentication design** defining per-endpoint rate limits, API key management patterns, and [RBAC](@/glossary/rbac.md) integration that balances security with usability
- **Contract testing frameworks** that verify API behavior against OpenAPI specifications, catching breaking changes before they reach production

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [api-gateway-specialist-agent](@/agents/api-gateway-specialist-agent.md) | Gateway Partner | Coordinates API routing and facade patterns for gateway management |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Quality Reviewer | Reviews API implementations for design standard compliance |

## Enforcement

All API designs are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every endpoint must have complete typespec coverage, comprehensive error response documentation, and contract tests that validate request/response schemas. APIs without versioning strategy or missing deprecation policies are blocked at the quality gate. No API ships without OpenAPI specification validation passing.
