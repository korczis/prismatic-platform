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

Absinthe is the [GraphQL](@/technologies/graphql.md) toolkit used in the Prismatic Platform for building flexible, type-safe APIs. It provides a complete GraphQL implementation including queries, mutations, subscriptions, and middleware -- all integrated with [Elixir](@/glossary/elixir.md)'s type system and [OTP](@/technologies/erlang-otp.md) concurrency model.

The Prismatic Platform uses Absinthe to expose complex intelligence data through a unified GraphQL endpoint at `/graphql`. This enables clients to request exactly the data they need -- whether that is a simple agent status check or a deeply nested query combining [security rating](@/glossary/security-rating.md)s, compliance assessments, and asset inventories -- in a single request. Absinthe's Elixir-native schema DSL means GraphQL types are defined using familiar Elixir syntax with compile-time validation, catching schema errors before deployment.

Absinthe's subscription system, built on [Phoenix channels](@/technologies/websockets.md) and [PubSub](@/technologies/pubsub.md), powers real-time data feeds where clients receive instant updates when security ratings change, new vulnerabilities are discovered, or agent statuses shift. This is critical for the platform's security operations dashboards where stale data is unacceptable.

## Key Features

- **Schema DSL**: Elixir-native schema definition with compile-time type safety and validation
- **Subscriptions**: Real-time data pushes through Phoenix channels, integrated with PubSub for cluster-wide delivery
- **Dataloader**: Efficient batched data loading that prevents N+1 queries across all resolvers automatically
- **Middleware**: Request pipeline customization for authentication, authorization, logging, and error formatting
- **Relay Support**: Cursor-based pagination and global node identification for Relay-compatible clients
- **Introspection**: Full GraphQL introspection enabling GraphiQL playground and client SDK generation
- **Complexity Analysis**: Query complexity limiting to prevent abusive deeply-nested queries from overloading the server

## Platform Integration

Absinthe provides the GraphQL API layer for the platform. The schema is organized by domain, with separate type modules for agents, security, compliance, and intelligence.

```elixir
defmodule PrismaticWeb.Schema do
  use Absinthe.Schema

  import_types PrismaticWeb.Schema.AgentTypes
  import_types PrismaticWeb.Schema.SecurityTypes
  import_types PrismaticWeb.Schema.ComplianceTypes

  query do
    field :agents, list_of(:agent) do
      arg :status, :agent_status
      arg :domain, :string
      middleware Middleware.Authentication
      resolve &PrismaticWeb.Resolvers.Agents.list/3
    end

    field :security_rating, :rating do
      arg :domain, non_null(:string)
      middleware Middleware.Authentication
      resolve &PrismaticWeb.Resolvers.Security.rating/3
    end

    field :compliance_assessment, :assessment do
      arg :domain, non_null(:string)
      arg :frameworks, list_of(:compliance_framework)
      resolve &PrismaticWeb.Resolvers.Compliance.assess/3
    end
  end

  subscription do
    field :agent_status_changed, :agent do
      arg :domain, :string

      config fn args, _resolution ->
        topic = if args[:domain], do: "agents:#{args.domain}", else: "agents:all"
        {:ok, topic: topic}
      end
    end

    field :security_rating_changed, :rating_change do
      arg :domain, non_null(:string)

      config fn args, _resolution ->
        {:ok, topic: "perimeter:#{args.domain}"}
      end
    end
  end
end
```

Custom types map Elixir domain concepts to GraphQL types with documentation:

```elixir
defmodule PrismaticWeb.Schema.SecurityTypes do
  use Absinthe.Schema.Notation

  @desc "Security rating for a domain's external attack surface"
  object :rating do
    field :grade, non_null(:string)
    field :score, non_null(:integer)
    field :industry_percentile, :integer
    field :assessed_at, :datetime
    field :breakdown, :rating_breakdown
  end

  @desc "Detailed scoring breakdown by security category"
  object :rating_breakdown do
    field :ssl, :integer
    field :headers, :integer
    field :dns, :integer
    field :vulnerabilities, :integer
    field :compliance, :integer
  end

  enum :compliance_framework do
    value :nis2, description: "EU NIS2 Directive (2022/2555)"
    value :zkb, description: "Czech ZKB 264/2025 Sb."
  end
end
```

Dataloader integration prevents N+1 queries when resolving nested associations:

```elixir
defmodule PrismaticWeb.Schema.Middleware.Dataloader do
  def plugins do
    [Absinthe.Middleware.Dataloader | Absinthe.Plugin.defaults()]
  end

  def dataloader do
    Dataloader.new()
    |> Dataloader.add_source(:db, Dataloader.Ecto.new(PrismaticStorage.Repo))
  end
end
```

## Configuration

Absinthe endpoints are configured in the Phoenix router with separate paths for the API, the playground, and [WebSocket](@/glossary/websocket.md) subscriptions.

```elixir
# Absinthe configuration in router.ex
scope "/api" do
  pipe_through [:api, :authenticated]

  forward "/graphql", Absinthe.Plug, schema: PrismaticWeb.Schema
  forward "/graphiql", Absinthe.Plug.GraphiQL,
    schema: PrismaticWeb.Schema,
    interface: :playground,
    socket: PrismaticWeb.UserSocket
end

# Subscription socket in endpoint.ex
socket "/socket", PrismaticWeb.UserSocket,
  websocket: true,
  longpoll: false
```

## Best Practices

- **Organize types by domain** -- keep `AgentTypes`, `SecurityTypes`, and `ComplianceTypes` in separate modules for maintainability
- **Use Dataloader for all associations** -- manual resolver queries lead to N+1 problems; Dataloader batches automatically
- **Add authentication middleware** -- every query and mutation should pass through the authentication middleware before resolving
- **Limit query complexity** -- set `max_complexity` on the schema to prevent malicious queries from consuming excessive resources
- **Test resolvers independently** -- write unit tests for resolver functions and integration tests for the full GraphQL endpoint
- **Use `@desc` annotations** -- document every type, field, and argument; these descriptions appear in GraphiQL and generated docs

## Related Technologies

- [GraphQL](@/technologies/graphql.md) - The query language specification that Absinthe implements
- [Phoenix Framework](@/technologies/phoenix.md) - Web framework providing the HTTP and WebSocket transport
- [WebSockets](@/technologies/websockets.md) - Transport for GraphQL subscriptions via Phoenix channels
- [Ecto](@/technologies/ecto.md) - Data layer powering Dataloader and resolver queries
- [Phoenix PubSub](@/technologies/pubsub.md) - Event system driving subscription notifications

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Hosts the GraphQL endpoint and GraphiQL playground
- [prismatic_api](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md) that complements the GraphQL interface
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security data exposed through GraphQL queries and subscriptions
