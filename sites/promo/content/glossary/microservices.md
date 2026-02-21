+++
title = "Microservices"
weight = 55
[extra]
category = "architecture"
description = "Architectural style decomposing applications into small, independently deployable services"
related_terms = ["bounded-context", "domain-driven-design", "api-gateway", "distributed-system", "umbrella-application"]
+++

## Definition

Microservices is an architectural style in which an application is structured as a collection of small, loosely coupled, independently deployable services, each implementing a single business capability, owning its data store, and communicating with other services through well-defined APIs (typically HTTP/REST, gRPC, or asynchronous messaging). Each service can be developed, tested, deployed, scaled, and maintained independently by a small team, enabling organizational scalability where multiple teams work on different services in parallel without tight coordination.

The microservices architecture emerged as a response to the limitations of monolithic applications, where all functionality resides in a single deployable unit. In a monolith, changes to any component require rebuilding and redeploying the entire application, scaling requires replicating the entire application even when only one component is the bottleneck, and a failure in one component can cascade to bring down the entire system. Microservices address these limitations by decomposing the monolith into independently operable units, trading the simplicity of a single deployment for the flexibility of independent lifecycle management.

However, microservices introduce substantial distributed systems complexity: network communication replaces function calls, data consistency requires distributed transactions or eventual consistency patterns, debugging spans multiple services, and deployment requires orchestration infrastructure (Kubernetes, service mesh). The decision between monolithic and microservice architectures is not a matter of one being superior to the other but of understanding which complexity profile better fits the organization's size, team structure, deployment requirements, and operational maturity.

## Overview

### The Monolith-Microservice Spectrum

Modern architectures exist on a spectrum rather than as a binary choice:

| Architecture | Description | Deployment | Communication | Team Model |
|-------------|-------------|------------|---------------|------------|
| **Monolith** | Single deployable unit, all code in one process | One artifact | Function calls | One team or shared codebase |
| **Modular monolith** | Single deployment with strong internal module boundaries | One artifact | Function calls | Multiple teams, shared deployment |
| **Microservices** | Multiple independent deployments | Many artifacts | Network (HTTP, gRPC, messaging) | Independent teams per service |
| **Serverless** | Functions deployed individually, no server management | Per-function | Event-driven | Per-function ownership |

### Key Principles

| Principle | Description | Tradeoff |
|-----------|-------------|----------|
| **Single responsibility** | Each service implements one business capability | More services to manage |
| **Data ownership** | Each service owns its database/storage | Cross-service queries require APIs |
| **Independent deployment** | Services deploy without coordinating with others | Version compatibility complexity |
| **Technology freedom** | Each service can use different languages/frameworks | Operational diversity overhead |
| **Resilience** | Service failure is isolated, does not cascade | Requires circuit breakers, retries |
| **Scalability** | Scale individual services based on their load | Container orchestration overhead |

### Communication Patterns

| Pattern | Protocol | Use Case | Coupling | Latency |
|---------|----------|----------|----------|---------|
| **Synchronous REST** | HTTP/JSON | Simple CRUD, queries | Higher | Medium |
| **Synchronous gRPC** | HTTP/2 + Protobuf | Performance-critical, typed APIs | Higher | Low |
| **Async messaging** | AMQP, Kafka | Event-driven, eventual consistency | Lower | Higher |
| **Event sourcing** | Event log | Audit trails, temporal queries | Lowest | Varies |

## Technical Details

### Service Decomposition Strategies

| Strategy | Approach | Example |
|----------|----------|---------|
| **By business capability** | Each service maps to a business function | Payment service, Inventory service |
| **By domain (DDD)** | Services align with bounded contexts | Order context, Shipping context |
| **By data ownership** | Services grouped by data domain | Customer data service, Product catalog |
| **Strangler fig** | Incrementally extract from monolith | Extract authentication first, then billing |

### Challenges of Microservices

| Challenge | Description | Mitigation |
|-----------|-------------|------------|
| **Distributed transactions** | ACID across services is extremely difficult | Saga pattern, eventual consistency |
| **Service discovery** | Services must find each other dynamically | Service registry (Consul, DNS) |
| **Data consistency** | Each service has its own data store | Event-driven synchronization |
| **Debugging** | Request spans multiple services | Distributed tracing (OpenTelemetry) |
| **Testing** | Integration testing requires running multiple services | Contract testing, consumer-driven contracts |
| **Deployment** | Coordinating many deployments | CI/CD pipelines, Kubernetes |
| **Network latency** | Every service call adds network overhead | Caching, batching, co-location |
| **Operational overhead** | Monitoring, logging, alerting for each service | Centralized observability platform |

### The Fallacy of Distributed Computing

Microservices are subject to all eight fallacies of distributed computing:

1. The network is reliable
2. Latency is zero
3. Bandwidth is infinite
4. The network is secure
5. Topology does not change
6. There is one administrator
7. Transport cost is zero
8. The network is homogeneous

Each fallacy represents a class of failures that do not exist in monolithic architectures but must be handled in microservices through retries, circuit breakers, timeouts, encryption, service discovery, and careful capacity planning.

## Implementation in Prismatic Platform

The Prismatic Platform takes a distinctive approach: achieving microservice-like modularity within a monolithic deployment through its Elixir umbrella architecture. This "modular monolith" pattern provides the organizational benefits of microservices without the distributed systems complexity:

```elixir
defmodule PrismaticPlatform.Application do
  @moduledoc """
  Top-level application demonstrating umbrella architecture that
  provides microservice-like modularity in a single BEAM deployment.
  Each umbrella app is an independent bounded context with explicit
  dependency declarations.
  """

  use Application

  @impl Application
  def start(_type, _args) do
    children = [
      # Each umbrella app starts its own supervision tree
      # Dependencies are declared in mix.exs, not runtime discovery
      {PrismaticStorageCore.Supervisor, []},
      {PrismaticStorage.Supervisor, []},
      {PrismaticAgents.Supervisor, []},
      {PrismaticPerimeter.Supervisor, []},
      {PrismaticVisitorIntelligence.Supervisor, []},
      {PrismaticSafety.Supervisor, []},
      {PrismaticWeb.Supervisor, []},
      {PrismaticApi.Supervisor, []}
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

### Umbrella vs Microservices Comparison

| Aspect | Prismatic Umbrella | Traditional Microservices |
|--------|-------------------|--------------------------|
| **Deployment** | Single BEAM release | Multiple containers/services |
| **Communication** | Function calls (in-process) | HTTP/gRPC/messaging (network) |
| **Data sharing** | Shared PostgreSQL with schema boundaries | Database per service |
| **Latency** | Microseconds (function call) | Milliseconds (network) |
| **Transactions** | ACID across apps (same DB) | Saga/eventual consistency |
| **Failure isolation** | OTP supervision trees | Service mesh, circuit breakers |
| **Independent testing** | Each app compilable/testable alone | Each service runnable alone |
| **Dependency management** | mix.exs declares inter-app deps | API contracts, versioning |
| **Team boundaries** | App ownership (same repo) | Service ownership (separate repos) |
| **Operational cost** | Single deployment to manage | N deployments to manage |

### Why Umbrella Over Microservices

```elixir
# The meta-rule that guides Prismatic's architecture:
# "If the same solution could be written identically in Node.js, it's WRONG."

# Microservices + REST is the Node.js way.
# OTP umbrella + supervision is the Elixir/OTP way.
# The BEAM provides the process isolation, fault tolerance, and
# distribution primitives that microservices frameworks simulate.
```

The BEAM virtual machine provides most of what microservices architectures simulate through external infrastructure. Process isolation provides failure boundaries, supervision trees provide automatic recovery, message passing provides asynchronous communication, and distribution provides cross-node deployment. Layering HTTP-based microservices on top of the BEAM means paying the distributed systems tax without receiving its benefits.

## Comparison with Alternatives

| Architecture | Best For | Team Size | Operational Maturity | Prismatic Relevance |
|-------------|----------|-----------|---------------------|---------------------|
| **Monolith** | Small teams, early stage | 1-10 | Low | Starting point |
| **Modular monolith (umbrella)** | Medium teams, BEAM/OTP | 5-50 | Medium | **Current architecture** |
| **Microservices** | Large organizations, polyglot | 50+ | High | Not needed (BEAM handles it) |
| **Serverless** | Event-driven, variable load | Any | Low (managed) | Complementary for specific tasks |

## Best Practices

1. **Start Monolithic, Extract When Needed**: Do not begin with microservices. Start with a well-structured monolith (or umbrella), and extract services only when organizational scaling demands it. Premature decomposition creates complexity without benefit.

2. **Define Clear Boundaries First**: Whether using microservices or umbrella apps, establish bounded contexts before writing code. Each boundary should encapsulate a cohesive business capability with a well-defined API. The Prismatic Platform's 90 umbrella apps each represent a distinct bounded context.

3. **Prefer In-Process Communication**: When services run on the same platform (BEAM), prefer function calls over network communication. Network calls add latency, failure modes, and serialization overhead that in-process calls avoid.

4. **Use OTP for What Microservices Promise**: Process isolation, supervision trees, hot code reload, and distributed Erlang provide the benefits that microservices architectures simulate. Use the platform's native capabilities rather than reimplementing them through infrastructure.

5. **Accept the Tradeoffs Consciously**: If you choose microservices, accept the full complexity cost: distributed tracing, service discovery, circuit breakers, eventual consistency, contract testing, and deployment orchestration. Partial adoption leads to the worst of both worlds.

## Use Cases

- **Umbrella Application Architecture**: The Prismatic Platform's 90 umbrella applications demonstrate how microservice-like modularity is achieved within a monolithic BEAM deployment, with each app maintaining independent compilation, testing, and supervision.

- **API Gateway Pattern**: The `prismatic_api` application functions as an API gateway, exposing internal umbrella app functionality through a unified REST interface -- a pattern borrowed from microservices architecture.

- **Storage Adapter Abstraction**: The adapter pattern across 7 storage backends (ETS, Ecto, Meilisearch, KuzuDB, DuckDB, Redis, PostgreSQL) provides the data isolation that microservices achieve through database-per-service, but without network overhead.

- **Agent Specialization**: The 434 AIAD agents operate as specialized units with defined responsibilities, communicating through message passing -- achieving the single-responsibility principle of microservices through OTP processes.

## Related Concepts

- [Bounded Context](@/glossary/bounded-context.md) - DDD concept mapped to service or umbrella app boundaries
- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Methodology informing service decomposition
- [API Gateway](@/glossary/api-gateway.md) - Entry point for external access to services
- [Umbrella Application](@/glossary/umbrella-application.md) - Elixir mechanism providing microservice modularity
- [Distributed System](@/glossary/distributed-system.md) - Architecture pattern that microservices create
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Resilience pattern essential in microservices
- [Supervisor](@/glossary/supervisor.md) - OTP alternative to microservice fault isolation

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture and umbrella vs microservices analysis
- [Apps](@/apps/_index.md) - Catalog of 90 umbrella applications
- [Technologies](@/technologies/_index.md) - Technology stack and architectural patterns

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)