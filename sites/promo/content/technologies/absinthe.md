+++
title = "Absinthe"
weight = 14
[extra]
category = "web-framework"
description = "Full-featured GraphQL implementation for Elixir with subscription support and dataloader integration"
url = "https://hexdocs.pm/absinthe/"
version = "1.7+"
icon = "absinthe"
color = "pink"
+++

## Overview

Absinthe is the GraphQL toolkit used in the Prismatic Platform for building flexible, type-safe APIs. It provides a complete GraphQL implementation including queries, mutations, subscriptions, and middleware -- all integrated with Elixir's type system and OTP concurrency model.

The Prismatic Platform uses Absinthe to expose complex intelligence data through a unified GraphQL endpoint. This enables clients to request exactly the data they need -- whether that is a simple agent status check or a deeply nested query combining security ratings, compliance assessments, and asset inventories -- in a single request.

Absinthe's subscription system, built on Phoenix channels, powers real-time data feeds where clients receive instant updates when security ratings change, new vulnerabilities are discovered, or agent statuses shift.

## Key Features

- **Schema DSL**: Elixir-native schema definition with type safety
- **Subscriptions**: Real-time data through Phoenix channels
- **Dataloader**: Efficient batched data loading to prevent N+1 queries
- **Middleware**: Request pipeline customization for auth, logging, and validation
- **Relay Support**: Cursor-based pagination and node identification
- **Introspection**: Full GraphQL introspection for tooling support

## Platform Integration

Absinthe provides the GraphQL API layer for the platform.

```elixir
defmodule PrismaticWeb.Schema do
  use Absinthe.Schema
  import_types PrismaticWeb.Schema.AgentTypes
  import_types PrismaticWeb.Schema.SecurityTypes

  query do
    field :agents, list_of(:agent) do
      arg :status, :agent_status
      resolve &PrismaticWeb.Resolvers.Agents.list/3
    end

    field :security_rating, :rating do
      arg :domain, non_null(:string)
      resolve &PrismaticWeb.Resolvers.Security.rating/3
    end
  end

  subscription do
    field :agent_status_changed, :agent do
      config fn _, _ -> {:ok, topic: "agents:status"} end
    end
  end
end
```

## Configuration

```elixir
# Absinthe configuration in router
forward "/graphql", Absinthe.Plug, schema: PrismaticWeb.Schema
forward "/graphiql", Absinthe.Plug.GraphiQL,
  schema: PrismaticWeb.Schema,
  interface: :playground
```

## Related Technologies

- [GraphQL](@/technologies/graphql.md) - The query language specification
- [Phoenix Framework](@/technologies/phoenix.md) - Web framework integration
- [WebSockets](@/technologies/websockets.md) - Transport for subscriptions
- [Ecto](@/technologies/ecto.md) - Data layer for resolvers

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - GraphQL endpoint host
- [prismatic_api](@/apps/prismatic-api.md) - API gateway
