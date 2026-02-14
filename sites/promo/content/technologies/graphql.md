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
+++

## Overview

GraphQL is the API query language used in the Prismatic Platform for flexible, client-driven data fetching. Unlike [REST API](@/glossary/rest-api.md)s where the server determines the response structure, GraphQL lets clients specify exactly which fields they need, eliminating over-fetching and under-fetching problems that are common in traditional API designs.

The Prismatic Platform exposes a GraphQL endpoint through [Absinthe](@/technologies/absinthe.md) that provides access to agents, [security rating](@/glossary/security-rating.md)s, compliance assessments, [OSINT](@/glossary/osint.md) intelligence, and system [metrics](@/glossary/metrics.md). This enables diverse clients -- [LiveView](@/technologies/phoenix-liveview.md) dashboards, mobile apps, CLI tools, and external integrations -- to each request precisely the data they need in a single query. For example, a mobile client can request only agent names and statuses, while the full desktop dashboard fetches the complete agent profile including activity history and domain assignments.

GraphQL's type system provides self-documenting APIs with introspection, enabling tools like GraphiQL to offer autocomplete, validation, and documentation automatically. The platform serves GraphiQL at `/graphiql` for interactive schema exploration during development.

## Key Features

- **Type System**: Strong typing with scalars, objects, enums, unions, and interfaces -- mapped from [Elixir](@/glossary/elixir.md) types via Absinthe
- **Client-Specified Queries**: Request exactly the data needed, reducing payload size and eliminating waterfall requests
- **Single Endpoint**: One URL (`/graphql`) serves all data needs, simplifying client configuration
- **Subscriptions**: Real-time data pushes through [WebSocket](@/technologies/websockets.md) connections for live updates
- **Introspection**: Self-documenting API with full schema exploration via GraphiQL playground
- **Fragments**: Reusable query components for DRY client code when fetching overlapping data sets
- **Batching**: Multiple queries in a single request, reducing round-trip overhead for dashboard initialization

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

Subscriptions power real-time dashboard updates without polling. When a security rating changes or a new vulnerability is discovered, subscribed clients receive the update immediately.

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

The schema itself uses Absinthe's module-based type system, with types organized by domain to keep the schema manageable across the platform's extensive data model.

## Best Practices

- **Use Dataloader** for all resolver data fetching to prevent N+1 query problems -- Absinthe's Dataloader batches database calls automatically
- **Define input types** for mutations rather than accepting raw arguments, ensuring validation at the schema level
- **Limit query depth** to prevent abusive deeply-nested queries that could overwhelm the server
- **Version through schema evolution** -- add new fields freely, deprecate old ones, never remove without migration
- **Use subscriptions** for real-time data instead of polling the query endpoint

## Related Technologies

- [Absinthe](@/technologies/absinthe.md) - Elixir GraphQL implementation powering the endpoint
- [OpenAPI](@/technologies/openapi.md) - REST API alternative exposed via the auto-introspecting [API gateway](@/glossary/api-gateway.md)
- [WebSockets](@/technologies/websockets.md) - Transport layer for GraphQL subscriptions
- [Ecto](@/technologies/ecto.md) - Database layer backing GraphQL resolvers

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Hosts the GraphQL endpoint and GraphiQL playground
- [prismatic_api](@/apps/prismatic-api.md) - REST API gateway that complements the GraphQL interface
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security data exposed through GraphQL queries
