+++
title = "GraphQL"
weight = 71
[extra]
category = "protocol"
description = "Query language for APIs providing a complete type system and runtime for fulfilling client-specified queries"
url = "https://graphql.org"
version = "Oct 2021"
icon = "graphql"
color = "pink"
status = "active"
reading_time = "9 min"
+++

## Overview

GraphQL is the API query language used in the Prismatic Platform for flexible, client-driven data fetching. Unlike REST APIs where the server determines the response structure, GraphQL lets clients specify exactly which fields they need, eliminating over-fetching and under-fetching problems that are common in traditional API designs. This client-specified query model is particularly valuable for the Prismatic Platform, which serves diverse clients with vastly different data requirements -- from lightweight mobile dashboards to full-featured desktop security operations interfaces.

The Prismatic Platform exposes a GraphQL endpoint through [Absinthe](@/technologies/absinthe.md) that provides access to agents, security ratings, compliance assessments, OSINT intelligence, and system metrics. This enables diverse clients -- [Phoenix LiveView](@/technologies/phoenix-liveview.md) dashboards, mobile apps, CLI tools, and external integrations -- to each request precisely the data they need in a single query. For example, a mobile client can request only agent names and statuses, while the full desktop dashboard fetches the complete agent profile including activity history and domain assignments. Both clients use the same endpoint, the same schema, and the same authentication, but receive only the data they requested.

GraphQL's type system provides self-documenting APIs with introspection, enabling tools like GraphiQL to offer autocomplete, validation, and documentation automatically. The platform serves GraphiQL at `/graphiql` for interactive schema exploration during development. This introspection capability means the API documentation is always in sync with the actual implementation -- there is no separate documentation system to maintain.

## Key Features

- **Type System**: Strong typing with scalars, objects, enums, unions, and interfaces -- mapped from [Elixir](@/technologies/elixir.md) types via Absinthe macros
- **Client-Specified Queries**: Request exactly the data needed, reducing payload size and eliminating waterfall requests
- **Single Endpoint**: One URL (`/graphql`) serves all data needs, simplifying client configuration and authentication
- **Subscriptions**: Real-time data pushes through [WebSocket](@/technologies/websockets.md) connections for live dashboard updates
- **Introspection**: Self-documenting API with full schema exploration via GraphiQL playground
- **Fragments**: Reusable query components for DRY client code when fetching overlapping data sets
- **Batching**: Multiple queries in a single request, reducing round-trip overhead for dashboard initialization
- **Input Validation**: Schema-level validation of all inputs before resolver execution

## Platform Integration

GraphQL provides flexible data access across the platform. The schema exposes the core domains: agents, security, compliance, and intelligence.

```graphql
# Query agent status with security context
query AgentDashboard($domain: String!) {
  agents(status: ACTIVE) {
    name
    domain
    status
    lastActivity
    healthScore
  }

  securityRating(domain: $domain) {
    grade
    score
    industryPercentile
    breakdown {
      ssl
      headers
      vulnerabilities
      compliance
    }
  }

  complianceStatus(domain: $domain, frameworks: [NIS2, ZKB]) {
    framework
    score
    requirements {
      name
      status
      evidence
    }
  }
}
```

Subscriptions power real-time dashboard updates without polling. When a security rating changes or a new vulnerability is discovered, subscribed clients receive the update immediately through the WebSocket connection.

```graphql
# Real-time security event subscription
subscription SecurityEvents($domain: String!) {
  securityRatingChanged(domain: $domain) {
    domain
    oldGrade
    newGrade
    changedAt
    triggeredBy
  }
}
```

## Architecture

GraphQL occupies the API layer between client applications and the platform's domain logic, with Absinthe providing the [Elixir](@/technologies/elixir.md)-native implementation.

| Layer | Component | Responsibility |
|-------|-----------|----------------|
| Transport | [Phoenix](@/technologies/phoenix.md) Router | HTTP endpoint and WebSocket connections |
| Schema | Absinthe Schema | Type definitions, query/mutation/subscription roots |
| Resolution | Absinthe Resolvers | Data fetching from domain services |
| Data Loading | Dataloader | Batch loading to prevent N+1 queries |
| Persistence | [Ecto](@/technologies/ecto.md) / [ETS](@/technologies/ets.md) | Database queries and cache lookups |
| Real-time | Absinthe Subscriptions | PubSub-triggered subscription delivery |
| Authentication | Plug Pipeline | Token verification before resolver access |

The schema is organized by domain to manage complexity across the platform's extensive data model.

```elixir
defmodule PrismaticWeb.Schema do
  use Absinthe.Schema

  import_types PrismaticWeb.Schema.AgentTypes
  import_types PrismaticWeb.Schema.SecurityTypes
  import_types PrismaticWeb.Schema.ComplianceTypes
  import_types PrismaticWeb.Schema.IntelligenceTypes

  query do
    import_fields :agent_queries
    import_fields :security_queries
    import_fields :compliance_queries
    import_fields :intelligence_queries
  end

  mutation do
    import_fields :agent_mutations
    import_fields :security_mutations
  end

  subscription do
    import_fields :security_subscriptions
    import_fields :agent_subscriptions
  end

  def context(ctx) do
    loader =
      Dataloader.new()
      |> Dataloader.add_source(:db, Dataloader.Ecto.new(Prismatic.Repo))

    Map.put(ctx, :loader, loader)
  end

  def plugins do
    [Absinthe.Middleware.Dataloader] ++ Absinthe.Plugin.defaults()
  end
end
```

## Performance Characteristics

GraphQL performance in the Prismatic Platform is optimized through Dataloader batching, query complexity limits, and caching.

| Metric | Target | Measured | Notes |
|--------|--------|----------|-------|
| Simple query response | < 50ms | ~15ms | Single-type queries with few fields |
| Complex dashboard query | < 200ms | ~80ms | Multi-type queries with nested fields |
| Subscription delivery | < 100ms | ~30ms | PubSub event to client delivery |
| Schema introspection | < 500ms | ~200ms | Full schema query (development only) |
| Dataloader batch | < 50ms | ~20ms | Batched database query per source |
| Query depth limit | 10 levels | Enforced | Prevents abusive deeply-nested queries |
| Query complexity limit | 1000 points | Enforced | Cost-based query analysis |

The Dataloader integration eliminates N+1 query problems by batching all database calls within a single GraphQL resolution cycle. Without Dataloader, a query fetching 100 agents with their domains would execute 101 database queries; with Dataloader, it executes 2.

## Configuration

The GraphQL endpoint is configured in the [Phoenix](@/technologies/phoenix.md) router with separate paths for the API endpoint and the interactive playground.

```elixir
# GraphQL endpoint configuration in router.ex
scope "/api" do
  pipe_through [:api, :authenticated]

  forward "/graphql", Absinthe.Plug,
    schema: PrismaticWeb.Schema

  forward "/graphiql", Absinthe.Plug.GraphiQL,
    schema: PrismaticWeb.Schema,
    interface: :playground,
    socket: PrismaticWeb.UserSocket
end
```

Query complexity and depth limits protect the endpoint from abusive queries.

```elixir
# Query complexity and depth configuration
config :prismatic_web, :graphql,
  max_complexity: 1000,
  max_depth: 10,
  default_page_size: 20,
  max_page_size: 100,
  subscription_ttl: :timer.hours(1)
```

## Best Practices

- **Use Dataloader** for all resolver data fetching to prevent N+1 query problems -- Absinthe's Dataloader batches database calls automatically
- **Define input types** for mutations rather than accepting raw arguments, ensuring validation at the schema level
- **Limit query depth** to prevent abusive deeply-nested queries that could overwhelm the server; the platform enforces a depth limit of 10
- **Version through schema evolution** -- add new fields freely, deprecate old ones with `deprecate: "reason"`, never remove without migration
- **Use subscriptions** for real-time data instead of polling the query endpoint
- **Implement pagination** with cursor-based connections (Relay specification) for all list fields to prevent unbounded result sets
- **Add query complexity costs** to expensive fields (e.g., computed security scores) to prevent resource-intensive queries
- **Use middleware** for cross-cutting concerns like authentication, authorization, and error handling rather than repeating logic in resolvers

## Comparison with Alternatives

| Feature | GraphQL | REST (OpenAPI) | gRPC | JSON-RPC |
|---------|---------|---------------|------|----------|
| Client-specified fields | Yes | No | No | No |
| Type system | Strong | Weak (schema optional) | Strong (protobuf) | None |
| Real-time | Subscriptions | SSE/Polling | Streaming | Polling |
| Introspection | Built-in | Swagger UI | Reflection | None |
| Batching | Single request | Multiple endpoints | Stream | Batch array |
| Caching | Complex (POST) | Simple (HTTP cache) | N/A | N/A |
| Platform Role | Flexible client API | Auto-introspecting gateway | Not used | Not used |

The Prismatic Platform uses both GraphQL (for flexible client queries) and REST via [OpenAPI](@/technologies/openapi.md) (for the auto-introspecting API gateway), choosing the appropriate protocol for each use case.

GraphQL's error handling model also provides significant advantages for the platform's security-sensitive operations. Unlike REST, where a partially failed request returns either success or failure, GraphQL can return partial data alongside granular error information for specific fields. This means a dashboard query that successfully retrieves agent data but fails to resolve a compliance score returns the available data with a structured error for the missing field, rather than failing entirely. This resilience is particularly valuable for the Prismatic Platform's composite dashboard views, where data is aggregated from multiple domain services that may have different availability characteristics. The type system also enables precise authorization at the field level -- certain sensitive fields like vulnerability details can require elevated permissions while the rest of the query resolves normally.

## Related Technologies

- [Absinthe](@/technologies/absinthe.md) - Elixir GraphQL implementation powering the endpoint
- [OpenAPI](@/technologies/openapi.md) - REST API alternative exposed via the auto-introspecting API gateway
- [WebSockets](@/technologies/websockets.md) - Transport layer for GraphQL subscriptions
- [Ecto](@/technologies/ecto.md) - Database layer backing GraphQL resolvers
- [Phoenix](@/technologies/phoenix.md) - Web framework hosting the GraphQL endpoint
- [ETS](@/technologies/ets.md) - In-memory cache for frequently queried data in resolvers

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Hosts the GraphQL endpoint and GraphiQL playground
- [prismatic_api](@/apps/prismatic-api.md) - REST API gateway that complements the GraphQL interface
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security data exposed through GraphQL queries
- [prismatic_agents](@/apps/prismatic-agents.md) - Agent data and subscriptions available through GraphQL
