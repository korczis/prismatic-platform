+++
title = "GraphQL"
weight = 12
[extra]
category = "api"
description = "Query language for APIs enabling clients to request exactly the data they need with a strongly-typed schema."
related_terms = ["openapi", "phoenix", "pubsub", "channel"]
+++

## Definition

GraphQL is a query language for APIs and a server-side runtime for executing those queries, developed internally at Facebook in 2012 and released as an open-source specification in 2015. Unlike [REST APIs](@/glossary/rest-api.md) where the server defines fixed endpoint-specific response shapes, GraphQL inverts the control by allowing clients to declare exactly which fields they need in a single request, and the server returns precisely that data---no more, no less. This client-driven data fetching eliminates the two most common inefficiencies of REST: over-fetching (receiving unnecessary fields) and under-fetching (requiring multiple sequential requests to assemble the needed data).

The GraphQL specification defines three operation types: queries (read operations), mutations (write operations), and subscriptions (real-time streaming operations). All operations are validated against a strongly-typed schema that serves as the contract between client and server. The schema defines every type, field, relationship, and argument available in the API, and the runtime ensures that queries are syntactically and semantically valid before execution. This type system enables powerful tooling---autocompletion in IDEs, automatic documentation generation, compile-time query validation, and type-safe client code generation.

A fundamental architectural distinction between GraphQL and REST is the endpoint model. REST distributes resources across many URL endpoints (`/api/assets`, `/api/assets/123/ratings`, `/api/compliance/nis2`), each returning a fixed structure. GraphQL exposes a single endpoint (typically `/graphql`) through which all operations are submitted as structured query documents. The server resolves each field in the query by calling resolver functions that can fetch data from databases, other APIs, caches, or any data source, composing the response incrementally.

## Schema-First Design

GraphQL uses a Schema Definition Language (SDL) to describe the API's type system. The schema is both the documentation and the contract:

```graphql
# GraphQL schema for security intelligence
type Query {
  asset(id: ID!): Asset
  assets(filter: AssetFilter, first: Int, after: String): AssetConnection!
  securityRating(domain: String!): SecurityRating
  complianceAssessment(domain: String!, frameworks: [Framework!]!): ComplianceReport
}

type Mutation {
  discoverAttackSurface(domain: String!): DiscoveryResult!
  updateAssetMetadata(id: ID!, metadata: JSON!): Asset!
}

type Subscription {
  securityAlerts(severity: Severity): SecurityAlert!
  assetDiscoveryProgress(domain: String!): DiscoveryProgress!
}

type Asset {
  id: ID!
  domain: String!
  type: AssetType!
  rating: SecurityRating
  compliance: [ComplianceScore!]!
  lastSeen: DateTime!
  metadata: JSON
}

type SecurityRating {
  grade: Grade!
  score: Int!
  factors: [RatingFactor!]!
  measuredAt: DateTime!
  industryPercentile: Int
}

enum Grade { A B C D E F }
enum Severity { CRITICAL HIGH MEDIUM LOW INFO }
enum Framework { NIS2 ZKB OWASP GDPR }

input AssetFilter {
  domain: String
  type: AssetType
  minScore: Int
  maxScore: Int
  grade: Grade
}
```

The schema-first approach means the API contract is designed before implementation, enabling frontend and backend teams to work in parallel once the schema is agreed upon.

## Resolver Architecture

Resolvers are functions that populate each field in a GraphQL response. They form a tree structure matching the query shape, with each resolver responsible for fetching data for its specific field:

```elixir
# Absinthe resolvers in Elixir
defmodule PrismaticApi.Resolvers.Asset do
  alias PrismaticPerimeter.Assets

  def get_asset(_parent, %{id: id}, _resolution) do
    case Assets.get(id) do
      {:ok, asset} -> {:ok, asset}
      {:error, :not_found} -> {:error, "Asset not found"}
    end
  end

  def list_assets(_parent, args, _resolution) do
    filter = Map.get(args, :filter, %{})
    pagination = Map.take(args, [:first, :after])

    case Assets.list(filter, pagination) do
      {:ok, connection} -> {:ok, connection}
      {:error, reason} -> {:error, reason}
    end
  end

  # Nested resolver: Asset -> SecurityRating
  def security_rating(%{id: asset_id}, _args, _resolution) do
    PrismaticPerimeter.Ratings.latest_for_asset(asset_id)
  end
end
```

Resolvers execute lazily---only fields requested by the client trigger their corresponding resolver functions. This means a query requesting only `{ asset(id: "123") { domain, type } }` will never execute the `security_rating` resolver, even though it is defined on the `Asset` type.

## N+1 Problem and DataLoader

The most significant performance challenge in GraphQL is the N+1 query problem: when a list of N parent records each trigger an individual database query to fetch a related child record, producing N+1 total queries instead of 2 (one for parents, one batch for children).

```graphql
# This query could trigger N+1 without DataLoader
{
  assets(first: 50) {
    edges {
      node {
        domain
        rating { grade, score }    # Without batching: 50 individual queries
        compliance { framework, score }  # Without batching: 50 more queries
      }
    }
  }
}
```

The solution is DataLoader, a batching and caching utility that collects all field-level data requests during a single execution tick and resolves them in batches:

```elixir
# Absinthe DataLoader configuration
defmodule PrismaticApi.Schema do
  use Absinthe.Schema

  def context(ctx) do
    loader =
      Dataloader.new()
      |> Dataloader.add_source(:ratings, Dataloader.Ecto.new(Repo))
      |> Dataloader.add_source(:compliance, Dataloader.Ecto.new(Repo))

    Map.put(ctx, :loader, loader)
  end

  def plugins do
    [Absinthe.Middleware.Dataloader | Absinthe.Plugin.defaults()]
  end
end
```

| Without DataLoader | With DataLoader |
|-------------------|-----------------|
| 1 query for 50 assets | 1 query for 50 assets |
| 50 queries for ratings | 1 batch query for 50 ratings |
| 50 queries for compliance | 1 batch query for 50 compliance records |
| **101 total queries** | **3 total queries** |

## Subscriptions for Real-Time Data

GraphQL subscriptions provide a declarative mechanism for real-time data delivery, where the server pushes updates to connected clients whenever specified events occur. In Elixir, Absinthe integrates subscriptions with [Phoenix Channels](@/glossary/channel.md) and [PubSub](@/glossary/pubsub.md):

```elixir
# Subscription definition
subscription do
  field :security_alert, :security_alert do
    arg :severity, :severity

    config fn args, _resolution ->
      topic = case args[:severity] do
        nil -> "security:alerts:*"
        severity -> "security:alerts:#{severity}"
      end
      {:ok, topic: topic}
    end

    trigger :create_alert, topic: fn alert ->
      ["security:alerts:*", "security:alerts:#{alert.severity}"]
    end
  end
end
```

Subscriptions use [WebSocket](@/glossary/websocket.md) connections (through Phoenix Channels) for persistent bidirectional communication, enabling real-time dashboards that update automatically when security events occur, asset discoveries complete, or compliance scores change.

## GraphQL vs REST Comparison

| Aspect | GraphQL | REST |
|--------|---------|------|
| **Endpoints** | Single (`/graphql`) | Multiple (`/api/resources/:id`) |
| **Data Fetching** | Client specifies fields | Server defines response shape |
| **Over-fetching** | Eliminated | Common (fixed responses) |
| **Under-fetching** | Eliminated (nested queries) | Common (multiple requests) |
| **Versioning** | Schema evolution (deprecation) | URL versioning (`/v1/`, `/v2/`) |
| **Caching** | Complex (POST requests, query-level) | Simple (HTTP caching, ETags) |
| **Error Handling** | Partial responses with errors | HTTP status codes |
| **Real-Time** | Built-in subscriptions | Requires separate WebSocket setup |
| **Tooling** | Schema-driven (introspection) | Spec-driven ([OpenAPI](@/glossary/openapi.md)) |
| **Learning Curve** | Higher (query language, schema) | Lower (HTTP conventions) |
| **File Uploads** | Not natively supported | Standard multipart/form-data |

## Absinthe - Elixir GraphQL

Absinthe is the premier GraphQL toolkit for Elixir, providing a complete implementation of the GraphQL specification with deep [Phoenix](@/glossary/phoenix.md) integration:

| Feature | Description |
|---------|-------------|
| **Schema DSL** | Elixir-native schema definition macros |
| **Middleware** | Composable request processing pipeline |
| **DataLoader** | Batch loading to prevent N+1 queries |
| **Subscriptions** | Real-time via Phoenix Channels |
| **Relay Support** | Connection-based pagination (cursor) |
| **Introspection** | Full schema introspection for tooling |
| **Complexity Analysis** | Query cost estimation to prevent abuse |

Absinthe's middleware system enables cross-cutting concerns like authentication, authorization, error formatting, and telemetry to be applied consistently across all resolvers without repetitive code.

## Context in Prismatic

The Prismatic Platform primarily uses REST via [OpenAPI](@/glossary/openapi.md) for its API layer (`prismatic_api` on port 4004), but GraphQL through Absinthe is positioned for client-facing query interfaces where flexible data retrieval is essential.

**Current Architecture**: The auto-introspecting REST API provides broad coverage of all `Prismatic*` facade modules through automatic endpoint discovery. This approach is optimal for server-to-server communication and simple CRUD operations where response shapes are predictable.

**GraphQL Use Cases**: GraphQL becomes advantageous for dashboard interfaces that need to compose data from multiple domains (security ratings + compliance scores + asset metadata) in a single request, reducing round-trips and enabling the frontend to request exactly the data needed for each view.

**Subscription Alignment**: GraphQL's subscription model integrates naturally with the platform's existing [PubSub](@/glossary/pubsub.md) and [Channel](@/glossary/channel.md) infrastructure. Security alerts, asset discovery progress, and quality metric updates can be delivered through GraphQL subscriptions using the same Phoenix PubSub backbone that powers [LiveView](@/glossary/liveview.md) real-time updates.

**Complementary Approach**: Rather than replacing REST, GraphQL complements it---REST handles server-to-server integration and simple queries, while GraphQL serves complex client-facing data needs where the flexibility of client-specified queries reduces frontend complexity.

## Related Terms

- [REST API](@/glossary/rest-api.md) - Alternative API architectural style with fixed endpoint responses
- [OpenAPI](@/glossary/openapi.md) - REST API specification standard, complementary to GraphQL's introspection
- [Phoenix](@/glossary/phoenix.md) - Framework providing GraphQL hosting via Absinthe library
- [PubSub](@/glossary/pubsub.md) - Messaging backbone powering GraphQL subscriptions
- [Channel](@/glossary/channel.md) - WebSocket transport layer for GraphQL subscription delivery
- [WebSocket](@/glossary/websocket.md) - Protocol enabling persistent connections for subscriptions
- [API Gateway](@/glossary/api-gateway.md) - Entry point routing requests to GraphQL and REST endpoints
- [Ecto](@/glossary/ecto.md) - Database layer accessed by GraphQL resolvers through DataLoader
- [LiveView](@/glossary/liveview.md) - Server-rendered alternative for real-time UI that shares PubSub infrastructure
- [Connection Pooling](@/glossary/connection-pooling.md) - Database pool management for resolver data fetching

## See Also

- [Architecture](@/architecture/_index.md) - Platform API architecture and data access patterns
- [Technologies](@/technologies/_index.md) - Technology stack including API layer
- [Apps](@/apps/_index.md) - Applications exposing GraphQL interfaces

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)