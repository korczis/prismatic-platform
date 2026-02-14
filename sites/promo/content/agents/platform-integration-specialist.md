+++
title = "platform-integration-specialist"
weight = 303
[extra]
domain = "integration"
level = "L3"
description = "Third-party platform integration and SaaS connectivity"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 135
quality_score = 31
+++

## Overview

The platform-integration-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's integration domain, responsible for designing, implementing, and maintaining connections between the platform and external third-party services, SaaS providers, and partner APIs. This agent manages the full integration lifecycle -- from API discovery and capability mapping through adapter implementation to ongoing health monitoring and version compatibility management. It ensures that external dependencies are isolated behind well-defined interfaces, preventing vendor lock-in and maintaining platform resilience.

Built on the [AIAD](@/glossary/aiad.md) standard and the [OTP](@/glossary/otp.md) supervision model, every integration managed by this agent runs within its own supervised process, with [circuit breaker](@/glossary/circuit-breaker.md) patterns preventing external service failures from cascading into the platform's core systems. The agent enforces the [NO MERCY](@/glossary/no-mercy.md) doctrine on integration quality: no adapter is deployed without comprehensive contract tests, error handling validation, and rate limit compliance verification.

## Operational Domain

The integration domain covers all external service connectivity including [REST API](@/glossary/rest-api.md)s, [GraphQL](@/glossary/graphql.md) endpoints, webhook receivers, OAuth flows, and streaming data connections. The agent maintains an integration [registry](@/glossary/registry-otp.md) that tracks all active connections, their health status, API version compatibility, and credential rotation schedules. Integration adapters follow the platform's [behaviour](@/glossary/behaviour.md)-based [adapter pattern](@/glossary/adapter-pattern.md), ensuring that any external service can be swapped for an alternative implementation without modifying consuming code.

## Key Capabilities

- **API discovery and mapping** -- Analyzes third-party API documentation and [OpenAPI](@/glossary/openapi.md) specifications to generate integration capability maps, identifying available endpoints, authentication requirements, and rate limit constraints
- **Adapter code generation** -- Produces [OTP](@/glossary/otp.md)-compliant integration adapters that implement platform behaviour contracts, including error handling, retry logic, and circuit breaker patterns
- **Health monitoring** -- Continuously monitors integration endpoint availability, response latency, error rates, and API version deprecation notices through [telemetry](@/glossary/telemetry.md) events
- **Credential lifecycle management** -- Tracks API key expiration, OAuth token refresh cycles, and certificate rotation requirements to prevent authentication failures
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-healing integration recovery when external services degrade
- **[SEADF](@/glossary/seadf.md) integration** for evolutionary improvement of adapter reliability based on failure pattern analysis

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to register new integrations and enforce adapter compliance standards.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/integration status` | Display health status of all active integrations | L3+ |
| `/integration register` | Register and configure a new external service integration | L3+ |
| `/integration audit` | Audit integration security and compliance posture | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [service-mesh-specialist](@/agents/service-mesh-specialist.md) | Manages service-to-service communication patterns for integration traffic |
| [code-quality-commander](@/agents/code-quality-commander.md) | Enforces quality standards on generated adapter code |
| [performance-benchmarking-agent](@/agents/performance-benchmarking-agent.md) | Validates integration adapter performance characteristics |

## Enforcement

All integrations must pass contract tests that validate both success and failure paths before deployment. The [NO MERCY](@/glossary/no-mercy.md) doctrine requires that every adapter handles timeout, authentication failure, [rate limiting](@/glossary/rate-limiting.md), and malformed response scenarios. No integration is promoted to production without complete [telemetry](@/glossary/telemetry.md) instrumentation.
