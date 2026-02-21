+++
title = "Phoenix"
weight = 23
[extra]
category = "framework"
description = "Elixir web framework built on OTP providing real-time capabilities through channels and LiveView, with fault-tolerant request handling via BEAM processes."
related_terms = ["otp", "beam", "liveview", "flowbite", "endpoint", "graphql", "channel", "elixir", "plug", "pubsub"]
keywords = ["Phoenix web framework", "Elixir Phoenix LiveView", "real-time web applications", "Phoenix channels WebSocket", "fault-tolerant web framework", "Phoenix request lifecycle", "server-rendered reactivity", "Phoenix framework architecture"]
tags = ["phoenix", "web-framework", "elixir", "liveview"]
+++

## Definition

Phoenix is a productive, fault-tolerant web framework written in Elixir that leverages [OTP](@/glossary/otp.md) and the [BEAM](@/glossary/beam.md) virtual machine for building scalable, real-time web applications. Created by Chris McCord in 2014, Phoenix combines the developer productivity of frameworks like Ruby on Rails with the performance and reliability characteristics of Erlang/OTP systems. It has since become the dominant web framework in the Elixir ecosystem, powering applications ranging from real-time collaboration tools to financial trading platforms.

Phoenix's architecture processes each HTTP request in an isolated BEAM process, meaning a slow or crashing request cannot affect other connections. This is a fundamental departure from thread-pooled frameworks (Rails, Django, Express) where a single hung request can exhaust the pool and bring down the entire application. With Phoenix, tens of thousands of simultaneous connections are routine, and millions are achievable on a single node -- a property inherited directly from BEAM's lightweight process model.

The framework's most significant innovation is [LiveView](@/glossary/liveview.md), which enables rich, interactive user interfaces rendered entirely on the server without custom JavaScript. Combined with Phoenix's channel system for real-time bidirectional communication through [WebSockets](@/glossary/websocket.md), Phoenix provides a complete stack for building modern web applications where real-time updates are first-class citizens rather than bolted-on afterthoughts.

## Architecture Overview

Phoenix follows a layered architecture where each layer has a clearly defined responsibility. Understanding this architecture is essential for building and maintaining Phoenix applications at scale.

### Request Lifecycle

Every HTTP request in Phoenix flows through a well-defined pipeline:

```
Client Request
    |
    v
Endpoint (Phoenix.Endpoint)
    |-- Static file serving
    |-- Session management
    |-- Request parsing
    |
    v
Router (Phoenix.Router)
    |-- Route matching
    |-- Pipeline selection (plug chains)
    |
    v
Controller / LiveView
    |-- Business logic
    |-- View rendering
    |
    v
Response (HTML, JSON, WebSocket upgrade)
```

Each layer is implemented as a chain of [Plugs](@/glossary/plug.md) -- composable functions that receive a connection struct, transform it, and pass it forward. This design makes the request lifecycle completely transparent and easily extensible.

### Core Components

| Component | Module | Responsibility |
|-----------|--------|---------------|
| **Endpoint** | `Phoenix.Endpoint` | HTTP server configuration, shared plugs, socket declarations |
| **Router** | `Phoenix.Router` | URL pattern matching, pipeline selection, scope grouping |
| **Controller** | `Phoenix.Controller` | Request handling, response rendering, action dispatch |
| **View / Component** | `Phoenix.Component` | Template rendering, HEEx compilation, component composition |
| **Channel** | `Phoenix.Channel` | WebSocket topic handlers, real-time bidirectional messaging |
| **Socket** | `Phoenix.Socket` | WebSocket connection lifecycle, authentication, transport |
| **PubSub** | `Phoenix.PubSub` | Distributed publish-subscribe for inter-process and inter-node messaging |
| **Presence** | `Phoenix.Presence` | CRDT-based distributed user tracking across nodes |

## Router and Pipelines

Phoenix's router uses a macro-based DSL that compiles routes into pattern-matching clauses at compile time, making route dispatch extremely fast. Routes are organized into scopes with shared pipeline configurations:

```elixir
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

  pipeline :api do
    plug :accepts, ["json"]
    plug PrismaticWeb.Plugs.APIAuth
    plug PrismaticWeb.Plugs.RateLimiter
  end

  scope "/", PrismaticWeb do
    pipe_through :browser

    live "/", DashboardLive
    live "/perimeter", PerimeterLive
    live "/perimeter/assets", PerimeterAssetsLive
    live "/perimeter/compliance", PerimeterComplianceLive
  end

  scope "/api/v1", PrismaticAPI do
    pipe_through :api

    get "/health", HealthController, :index
    get "/endpoints", EndpointController, :index
    post "/:app/:action", DispatchController, :dispatch
  end
end
```

Pipelines are one of Phoenix's most powerful abstractions. They allow different groups of routes to share authentication, content negotiation, and middleware logic without duplication, while keeping the routing DSL declarative and readable.

## Phoenix PubSub and Real-Time Communication

Phoenix includes a distributed publish-subscribe system (`Phoenix.PubSub`) that enables real-time communication between processes, both within a single node and across a [cluster](@/glossary/cluster.md) of BEAM nodes. PubSub is the backbone of both Channels and LiveView's real-time capabilities.

```elixir
# Subscribe to a topic from any process
Phoenix.PubSub.subscribe(Prismatic.PubSub, "perimeter:alerts")

# Broadcast to all subscribers (works across nodes in a cluster)
Phoenix.PubSub.broadcast(Prismatic.PubSub, "perimeter:alerts", %{
  type: :new_vulnerability,
  asset: "api.example.com",
  severity: :critical
})

# In a LiveView, handle the broadcast
def handle_info(%{type: :new_vulnerability} = alert, socket) do
  {:noreply, update(socket, :alerts, fn alerts -> [alert | alerts] end)}
end
```

PubSub adapters determine how messages propagate across nodes. The default `Phoenix.PubSub.PG2` adapter uses Erlang's built-in process groups for zero-configuration clustering. For larger deployments, Redis-backed adapters provide pub/sub across nodes that cannot form an Erlang cluster.

## Channels and WebSockets

Phoenix Channels provide a high-level abstraction for real-time bidirectional communication over [WebSockets](@/glossary/websocket.md). Each channel connection spawns a dedicated BEAM process, meaning a single Phoenix server can maintain hundreds of thousands of simultaneous WebSocket connections with each connection fully isolated.

```elixir
defmodule PrismaticWeb.PerimeterChannel do
  use Phoenix.Channel

  def join("perimeter:" <> domain, _params, socket) do
    send(self(), :after_join)
    {:ok, assign(socket, :domain, domain)}
  end

  def handle_info(:after_join, socket) do
    push(socket, "state", get_current_perimeter_state(socket.assigns.domain))
    {:noreply, socket}
  end

  def handle_in("scan_request", %{"target" => target}, socket) do
    {:ok, scan_id} = PrismaticPerimeter.initiate_scan(target)
    {:reply, {:ok, %{scan_id: scan_id}}, socket}
  end
end
```

### Presence

Phoenix.Presence provides distributed, real-time user tracking using CRDTs (Conflict-free Replicated Data Types). It tracks which users are connected to which topics across all nodes in a cluster, handling network partitions and node failures gracefully without a central coordination point.

## Telemetry Integration

Phoenix ships with comprehensive [telemetry](@/glossary/metrics.md) instrumentation, emitting events at every stage of request processing:

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:phoenix, :endpoint, :start]` | `system_time` | `conn`, `options` |
| `[:phoenix, :endpoint, :stop]` | `duration` | `conn`, `options` |
| `[:phoenix, :router_dispatch, :start]` | `system_time` | `conn`, `route`, `plug` |
| `[:phoenix, :router_dispatch, :stop]` | `duration` | `conn`, `route`, `plug` |
| `[:phoenix, :live_view, :mount, :start]` | `system_time` | `socket`, `params` |
| `[:phoenix, :live_view, :handle_event, :stop]` | `duration` | `socket`, `event` |
| `[:phoenix, :channel_joined]` | `duration` | `socket`, `params` |

The Prismatic Platform aggregates these telemetry events through its [observability](@/glossary/observability.md) infrastructure, feeding them into dashboards, alerting systems, and the quality floor guardian.

## Implementation in Prismatic Platform

Phoenix powers the Prismatic Platform's web interfaces through two separate Phoenix applications within the umbrella:

| Application | Port | Purpose | Key Routes |
|-------------|------|---------|------------|
| **prismatic_web** | 4000 | LiveView dashboards, real-time UI | `/`, `/perimeter`, `/perimeter/*` |
| **prismatic_api** | 4004 | Auto-introspecting REST API | `/api/v1/*`, `/api/swaggerui` |

The `prismatic_web` application uses [LiveView](@/glossary/liveview.md) with [Flowbite](@/glossary/flowbite.md) components and [TailwindCSS](@/glossary/tailwindcss.md) for all dashboards, including the Perimeter EASM dashboard, agent monitoring views, and the quality floor guardian interface.

The `prismatic_api` application leverages Phoenix's [Plug](@/glossary/plug.md) pipeline and [OpenAPI](@/glossary/openapi.md) specification (via OpenApiSpex) for automatic [REST API](@/glossary/rest-api.md) generation.

## Performance Characteristics

Phoenix consistently ranks among the fastest web frameworks in benchmarks:

| Metric | Typical Value | Why It Matters |
|--------|---------------|----------------|
| **Throughput** | 100K+ req/s (JSON), 50K+ req/s (HTML) | Handles traffic spikes without horizontal scaling |
| **Latency (p50)** | < 1ms for simple requests | Fast median response for typical operations |
| **Latency (p99)** | < 10ms under normal load | Consistent tail latency due to per-process GC |
| **WebSocket connections** | 2M+ per node (demonstrated) | Each connection is a lightweight BEAM process |
| **Memory per connection** | ~10KB (channel), ~50KB (LiveView) | Efficient resource usage enables high concurrency |
| **Graceful degradation** | Linear, not cliff | No thread pool exhaustion; each request is independent |

The linear degradation property is Phoenix's killer feature for production systems. Thread-pooled frameworks exhibit a cliff effect -- they perform well up to the pool size limit, then collapse catastrophically. Phoenix degrades linearly: the 10,001st concurrent request is only marginally slower than the 10,000th.

## Deployment and Releases

Phoenix applications are deployed as OTP [releases](@/glossary/release.md) -- self-contained packages that include the Erlang runtime, compiled BEAM bytecode, and all dependencies:

```elixir
def project do
  [
    releases: [
      prismatic: [
        include_executables_for: [:unix],
        applications: [
          prismatic_web: :permanent,
          prismatic_api: :permanent,
          runtime_tools: :permanent
        ]
      ]
    ]
  ]
end
```

The Prismatic Platform packages Phoenix releases into [Docker](@/glossary/docker.md) containers using multi-stage builds, deploying to [Fly.io](@/glossary/fly-io.md) with staging and production environments.

## Related Terms

- [OTP](@/glossary/otp.md) - Foundation runtime Phoenix is built upon
- [BEAM](@/glossary/beam.md) - Virtual machine executing Phoenix processes
- [LiveView](@/glossary/liveview.md) - Phoenix's real-time server-rendered UI framework
- [Plug](@/glossary/plug.md) - Composable middleware specification powering Phoenix pipelines
- [Channel](@/glossary/channel.md) - WebSocket-based real-time communication layer
- [PubSub](@/glossary/pubsub.md) - Distributed publish-subscribe for real-time events
- [Ecto](@/glossary/ecto.md) - Database toolkit commonly paired with Phoenix
- [Endpoint](@/glossary/endpoint.md) - HTTP server entry point in Phoenix applications
- [Flowbite](@/glossary/flowbite.md) - UI component library used with Phoenix LiveView
- [TailwindCSS](@/glossary/tailwindcss.md) - Utility-first CSS framework used in Phoenix templates
- [OpenAPI](@/glossary/openapi.md) - API specification standard for Phoenix REST endpoints
- [WebSocket](@/glossary/websocket.md) - Transport protocol for Channels and LiveView

## See Also

- [prismatic_web](../../../apps/prismatic_web/README.md) -- Phoenix web application on port 4000
- [prismatic_api](../../../apps/prismatic_api/README.md) -- Phoenix API application on port 4004
- [prismatic_perimeter_web](../../../apps/prismatic_perimeter_web/README.md) -- Perimeter Phoenix LiveView
- [prismatic_hawkeye_web](../../../apps/prismatic_hawkeye_web/README.md) -- HAWKEYE Phoenix LiveView
- [Architecture](@/architecture/_index.md) -- Platform architecture
- [REST API](@/glossary/rest-api.md) -- API design pattern implemented with Phoenix
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- Reliability through BEAM process isolation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)