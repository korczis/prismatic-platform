+++
title = "Microservices"
weight = 55
[extra]
category = "architecture"
description = "Architectural style decomposing applications into small, independently deployable services"
related_terms = ["bounded-context", "domain-driven-design", "api-gateway", "distributed-system", "umbrella-application"]
+++

## Definition

Microservices is an architectural style where an application is composed of small, independently deployable services that communicate through well-defined APIs. Each service owns its data, implements a single business capability, and can be developed, tested, deployed, and scaled independently. Microservices trade operational complexity for organizational scalability and deployment flexibility.

## Context in Prismatic

The Prismatic Platform takes a unique approach: it achieves microservice-like modularity within a monolithic deployment through its Elixir umbrella architecture. Each of the 90+ umbrella apps (prismatic_perimeter, prismatic_agents, prismatic_safety, etc.) is an independently compilable, testable bounded context with explicit dependencies -- but they deploy as a single BEAM release. This provides the modularity benefits of microservices without the distributed systems complexity of service-to-service communication.

## Key Characteristics

- **Umbrella Modularity**: 90+ apps provide microservice-like boundaries within a monolithic deployment
- **Independent Testing**: Each app has its own test suite and can be compiled and tested in isolation
- **Shared Runtime**: BEAM VM provides efficient in-process communication, avoiding network overhead

## Related Terms

- [Bounded Context](@/glossary/bounded-context.md) - DDD concept mapped to service boundaries
- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Methodology informing service decomposition
- [API Gateway](@/glossary/api-gateway.md) - Entry point for external access to services
- [Umbrella Application](@/glossary/umbrella-application.md) - Elixir mechanism providing microservice modularity

## See Also

- [Architecture](@/architecture/_index.md) - Service architecture patterns
- [Apps](@/apps/_index.md) - Umbrella app catalog
