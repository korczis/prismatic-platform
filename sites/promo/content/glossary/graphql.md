+++
title = "GraphQL"
weight = 12
[extra]
category = "api"
description = "Query language for APIs enabling clients to request exactly the data they need with a strongly-typed schema."
related_terms = ["openapi", "phoenix", "pubsub", "channel"]
+++

## Definition

GraphQL is a query language for APIs and a runtime for executing queries against a typed schema. Unlike REST, where the server defines fixed response shapes, GraphQL lets clients specify exactly which fields they need in a single request. The schema defines types, relationships, queries (reads), mutations (writes), and subscriptions (real-time updates). Introspection allows clients to discover the schema programmatically.

GraphQL eliminates over-fetching (getting too much data) and under-fetching (needing multiple requests) common in REST APIs.

## Context in Prismatic

The Prismatic Platform primarily uses REST via OpenAPI for its API layer (`prismatic_api`), but GraphQL is considered for client-facing query interfaces where flexible data retrieval is essential. The Absinthe library provides GraphQL support in Elixir with native Phoenix integration. GraphQL's subscription model aligns naturally with Phoenix's PubSub and Channel infrastructure for real-time data delivery.

## Key Characteristics

- **Client-Specified Queries**: Clients request exactly the fields they need
- **Strongly Typed Schema**: Server defines types; queries are validated against schema
- **Single Endpoint**: All operations go through one URL (vs. many REST endpoints)
- **Subscriptions**: Built-in real-time updates via WebSocket subscriptions

## Related Terms

- [OpenAPI](@/glossary/openapi.md) - REST API specification alternative to GraphQL
- [Phoenix](@/glossary/phoenix.md) - Framework providing GraphQL hosting via Absinthe
- [PubSub](@/glossary/pubsub.md) - Messaging backing GraphQL subscriptions
- [Channel](@/glossary/channel.md) - WebSocket transport for GraphQL subscriptions

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
