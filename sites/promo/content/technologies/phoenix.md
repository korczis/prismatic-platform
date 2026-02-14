+++
title = "Phoenix Framework"
weight = 10
[extra]
category = "web-framework"
description = "High-performance web framework for Elixir with real-time capabilities and productive developer experience"
url = "https://www.phoenixframework.org"
version = "1.7+"
icon = "phoenix"
color = "orange"
+++

## Overview

Phoenix is the web framework powering the Prismatic Platform's HTTP interfaces, real-time dashboards, and API endpoints. Built on [Elixir](@/glossary/elixir.md) and the [BEAM](@/glossary/beam.md), Phoenix achieves microsecond response times while handling thousands of concurrent connections -- performance characteristics that are essential for the platform's real-time intelligence processing and monitoring dashboards.

Phoenix's [channel](@/glossary/channel.md) system and [LiveView](@/glossary/liveview.md) enable the platform to push real-time updates to connected clients without the complexity of client-side JavaScript frameworks. The Prismatic Platform's security monitoring dashboards, agent status displays, and [OSINT](@/glossary/osint.md) data feeds all leverage Phoenix's real-time capabilities to deliver instant updates.

The framework's emphasis on convention over configuration, combined with its powerful routing, controller, and template systems, enables rapid development of new platform features while maintaining clean separation of concerns across the 90-application umbrella structure.

## Key Features

- **Microsecond Routing**: Compiled route dispatch for sub-millisecond request handling
- **Channels**: [WebSocket](@/glossary/websocket.md)-based real-time communication with presence tracking
- **LiveView**: Server-rendered real-time UI (see dedicated page)
- **[PubSub](@/glossary/pubsub.md)**: Distributed publish-subscribe for cross-node messaging
- **[Telemetry](@/glossary/telemetry.md)**: Built-in instrumentation for monitoring and [metrics](@/glossary/metrics.md)
- **Code Generation**: [Mix task](@/glossary/mix-task.md)s for scaffolding controllers, contexts, and schemas

## Platform Integration

Phoenix serves as the HTTP layer for multiple Prismatic applications.

```elixir
# Phoenix router for Prismatic Web
defmodule PrismaticWeb.Router do
  use PrismaticWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  scope "/", PrismaticWeb do
    pipe_through :browser

    live "/perimeter", PerimeterLive.Index, :index
    live "/perimeter/assets", PerimeterLive.Assets, :index
    live "/agents", AgentsLive.Index, :index
  end
end
```

## Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: PrismaticWeb.PubSub,
  live_view: [signing_salt: "secret_salt"]
```

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Real-time server-rendered UI
- [Plug](@/technologies/plug.md) - Middleware specification
- [Ecto](@/technologies/ecto.md) - Database layer
- [WebSockets](@/technologies/websockets.md) - Real-time communication [protocol](@/glossary/protocol.md)
- [Phoenix PubSub](@/technologies/pubsub.md) - Distributed messaging

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Main web interface (port 4000)
- [prismatic_api](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md) (port 4004)
