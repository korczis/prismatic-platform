+++
title = "API Gateway Specialist Agent"
weight = 35
[extra]
domain = "primary"
level = "L3"
description = "The API Gateway Specialist agent provides gateway and facade patterns for api management."
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "no-mercy", "liveview"]
domain_normalized = "primary"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The [API Gateway](@/glossary/api-gateway.md) Specialist Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Primary domain of the Prismatic Platform. This agent designs and maintains gateway and facade patterns that manage API traffic routing, request transformation, and cross-cutting concerns such as authentication, [rate limiting](@/glossary/rate-limiting.md), and request logging. The gateway layer serves as the single entry point for all external API consumers, providing a unified interface to the platform's distributed service architecture.

In the Prismatic ecosystem, the API gateway is not a simple reverse proxy. It implements intelligent request dispatch through the platform's auto-introspecting architecture, where [Prismatic API](@/glossary/prismatic-api.md) scans all facade modules at boot time and routes incoming requests to the appropriate module functions. The API Gateway Specialist ensures this dispatch mechanism handles edge cases including partial module availability, graceful degradation during deployments, and proper error propagation from backend services to API consumers.

## Operational Domain

The Primary domain covers core platform functionality with direct user-facing impact. The API Gateway Specialist focuses on the infrastructure that sits between external consumers and internal platform services, managing the complexity of routing, transformation, and policy enforcement at the API boundary. This agent ensures the gateway layer remains performant, reliable, and transparent.

## Key Capabilities

- **Request routing and dispatch** with pattern-based routing rules that map incoming API requests to appropriate backend modules, supporting both static configuration and auto-discovered endpoints
- **Facade pattern implementation** that presents simplified, consumer-friendly interfaces over complex internal service architectures, hiding implementation details and inter-service dependencies
- **Cross-cutting concern management** including authentication verification, rate limiting enforcement, request/response logging, and CORS policy application at the gateway level
- **[Circuit breaker](@/glossary/circuit-breaker.md) and fallback routing** that detects backend service failures and automatically routes requests to fallback handlers or cached responses, maintaining API availability
- **Request transformation pipelines** that normalize incoming requests, validate payload schemas, and transform responses to match consumer-expected formats across API versions

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [api-design-specialist-agent](@/agents/api-design-specialist-agent.md) | Design Authority | Receives API design specifications for gateway implementation |
| [cloud-security-specialist](@/agents/cloud-security-specialist.md) | Security Partner | Coordinates gateway security policies and authentication flows |

## Enforcement

All gateway operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every gateway route must have documented authentication requirements, rate limit configuration, and error handling behavior. Gateway configurations without health check endpoints or missing circuit breaker thresholds are rejected. No gateway change deploys without passing integration tests that verify end-to-end request flow from consumer through gateway to backend service.
