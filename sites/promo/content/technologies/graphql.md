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

GraphQL is the API query language used in the Prismatic Platform for flexible, client-driven data fetching. Unlike REST APIs where the server determines the response structure, GraphQL lets clients specify exactly which fields they need, eliminating over-fetching and under-fetching problems that are common in traditional API designs.

The Prismatic Platform exposes a GraphQL endpoint through Absinthe that provides access to agents, security ratings, compliance assessments, OSINT intelligence, and system metrics. This enables diverse clients -- LiveView dashboards, mobile apps, CLI tools, and external integrations -- to each request precisely the data they need in a single query.

GraphQL's type system provides self-documenting APIs with introspection, enabling tools like GraphiQL to offer autocomplete, validation, and documentation automatically.

## Key Features

- **Type System**: Strong typing with scalars, objects, enums, unions, interfaces
- **Client-Specified Queries**: Request exactly the data needed
- **Single Endpoint**: One URL serves all data needs
- **Subscriptions**: Real-time data through WebSocket connections
- **Introspection**: Self-documenting API with schema exploration
- **Fragments**: Reusable query components for DRY client code

## Platform Integration

GraphQL provides flexible data access across the platform.

```graphql
# Query agent status with security context
query AgentDashboard($domain: String!) {
  agents(status: ACTIVE) {
    name
    domain
    status
    lastActivity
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
}
```

## Configuration

```elixir
# GraphQL endpoint configuration
forward "/graphql", Absinthe.Plug,
  schema: PrismaticWeb.Schema

forward "/graphiql", Absinthe.Plug.GraphiQL,
  schema: PrismaticWeb.Schema,
  interface: :playground,
  socket: PrismaticWeb.UserSocket
```

## Related Technologies

- [Absinthe](@/technologies/absinthe.md) - Elixir GraphQL implementation
- [OpenAPI](@/technologies/openapi.md) - REST API alternative
- [WebSockets](@/technologies/websockets.md) - Subscription transport

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - GraphQL endpoint
