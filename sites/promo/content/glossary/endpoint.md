+++
title = "Endpoint"
weight = 15
[extra]
category = "architecture"
description = "Phoenix entry point that handles all incoming HTTP connections, configuring plugs, sockets, and serving static assets."
related_terms = ["phoenix", "plug", "liveview", "channel", "websocket", "pubsub", "rest-api", "tls", "rate-limiting", "supervisor"]
+++

## Definition

A Phoenix Endpoint is the boundary module through which all HTTP requests enter a [Phoenix](@/glossary/phoenix.md) application. Defined using the `Phoenix.Endpoint` behaviour, it acts as the outermost [Plug](@/glossary/plug.md) pipeline -- a sequence of composable middleware transformations applied to every request before it reaches the router. The endpoint is responsible for foundational concerns that apply universally: starting the HTTP server (Cowboy or Bandit), serving static files, parsing request bodies, managing sessions, configuring [WebSocket](@/glossary/websocket.md) and [LiveView](@/glossary/liveview.md) socket paths, enabling code reloading in development, and initializing the [PubSub](@/glossary/pubsub.md) system for real-time broadcasting.

Each Phoenix application has exactly one endpoint module, which is started as a child of the application's [supervision tree](@/glossary/supervisor.md). The endpoint supervises the HTTP listener, the PubSub adapter, and any socket handlers. This means that if the HTTP server crashes, the supervisor restarts it automatically without affecting the rest of the application -- a direct benefit of [OTP](@/glossary/otp.md) process isolation.

The endpoint sits between the web server and the router in Phoenix's request processing pipeline. Its plug chain executes in order for every request, making it the correct place for cross-cutting concerns like request logging, CORS headers, security headers, and [rate limiting](@/glossary/rate-limiting.md). The router, by contrast, handles path-specific dispatching to controllers and [LiveView](@/glossary/liveview.md) modules.

## Implementation in Prismatic Platform

The Prismatic Platform operates multiple Phoenix endpoints across its umbrella architecture, each serving a distinct concern. `PrismaticWeb.Endpoint` (port 4000) serves the [LiveView](@/glossary/liveview.md) dashboard with real-time security monitoring, agent status feeds, the Perimeter [EASM](@/glossary/easm.md) interface, and quality floor guardian views. `PrismaticApi.Endpoint` (port 4004) handles the auto-introspecting [REST API](@/glossary/rest-api.md) with [OpenAPI](@/glossary/openapi.md) spec generation and SwaggerUI. Each endpoint configures its own plug pipeline, socket connections, static asset paths, and PubSub adapter independently, while sharing the same [BEAM](@/glossary/beam.md) node and supervision infrastructure.

The multi-endpoint architecture allows the platform to apply different security policies, rate limits, and authentication mechanisms to the web dashboard and API gateway without cross-contamination. API requests pass through `APIAuth` plugs with [JWT](@/glossary/jwt.md) token validation, while dashboard requests use session-based authentication with CSRF protection.

## Plug Pipeline Architecture

The endpoint's plug pipeline processes every incoming request through a deterministic sequence of transformations. The order matters -- each plug can modify the connection, halt processing, or pass it to the next plug.

| Pipeline Stage | Plug | Purpose |
|---------------|------|---------|
| **1. Code Reloader** | `Plug.CodeReloader` | Recompiles changed modules (dev only) |
| **2. Request ID** | `Plug.RequestId` | Assigns unique ID for [distributed tracing](@/glossary/distributed-tracing.md) |
| **3. Telemetry** | `Plug.Telemetry` | Emits request [metrics](@/glossary/metrics.md) for [observability](@/glossary/observability.md) |
| **4. Static Files** | `Plug.Static` | Serves CSS, JS, images from `priv/static` |
| **5. Body Parser** | `Plug.Parsers` | Parses JSON, URL-encoded, and multipart bodies |
| **6. Method Override** | `Plug.MethodOverride` | Supports PUT/PATCH/DELETE via POST form data |
| **7. Head** | `Plug.Head` | Converts HEAD requests to GET (discards body) |
| **8. Session** | `Plug.Session` | Manages encrypted cookie-based sessions |
| **9. Router** | `AppWeb.Router` | Dispatches to controllers, LiveView, or channels |

```elixir
defmodule PrismaticWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :prismatic_web

  # LiveView socket configuration
  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]],
    longpoll: false

  # Static file serving with cache headers
  plug Plug.Static,
    at: "/",
    from: :prismatic_web,
    gzip: true,
    only: ~w(assets fonts images favicon.ico robots.txt)

  # Development code reloading
  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug PrismaticWeb.Router
end
```

## Socket Configuration

The endpoint is the sole location where WebSocket and LiveView socket paths are declared. Socket configuration determines how real-time connections are established, authenticated, and supervised.

```elixir
# LiveView socket -- server-rendered real-time UI
socket "/live", Phoenix.LiveView.Socket,
  websocket: [
    connect_info: [session: @session_options],
    timeout: 45_000
  ]

# Custom channel socket -- bidirectional event communication
socket "/agent_socket", PrismaticWeb.AgentSocket,
  websocket: [
    connect_info: [:peer_data, :x_headers],
    timeout: 60_000
  ],
  longpoll: [timeout: 60_000]
```

Each socket declaration creates a supervised process tree for managing connections. The `websocket` and `longpoll` options configure transport-specific parameters. The `connect_info` option controls what connection metadata (session data, peer IP, headers) is available during the socket's `connect/3` callback for authentication decisions.

| Socket Type | Transport | Use Case in Prismatic |
|------------|-----------|----------------------|
| **LiveView Socket** | WebSocket | Dashboard real-time updates, EASM monitoring |
| **Channel Socket** | WebSocket + LongPoll | Agent status feeds, inter-component events |
| **LiveReload Socket** | WebSocket | Development-only hot reload (disabled in prod) |

## Static File Serving

The endpoint's `Plug.Static` configuration serves compiled frontend assets directly from the application's `priv/static` directory without routing through the application layer. This provides efficient static file delivery with proper cache headers.

| Option | Value | Effect |
|--------|-------|--------|
| `at` | `"/"` | URL prefix for static files |
| `from` | `:prismatic_web` | OTP app whose `priv/static` to serve |
| `gzip` | `true` | Serve `.gz` variants when client accepts |
| `only` | `~w(assets fonts images ...)` | Whitelist of directories/files to serve |
| `cache_control_for_etags` | `"public, max-age=31536000"` | Long-term caching for fingerprinted assets |

In production, static files are typically served by a CDN or reverse proxy (Fly.io's edge network for Prismatic), but the endpoint's `Plug.Static` serves as a reliable fallback and is the primary mechanism during development.

## Configuration and Runtime Settings

Endpoint configuration combines compile-time and runtime settings, supporting different behaviors across environments.

```elixir
# config/config.exs -- compile-time defaults
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "localhost"],
  render_errors: [
    formats: [html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: PrismaticWeb.PubSub,
  live_view: [signing_salt: "secret_salt"]

# config/runtime.exs -- runtime configuration from environment
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: System.get_env("PHX_HOST", "localhost"), port: 443, scheme: "https"],
  http: [
    ip: {0, 0, 0, 0, 0, 0, 0, 0},
    port: String.to_integer(System.get_env("PORT", "4000"))
  ],
  secret_key_base: System.fetch_env!("SECRET_KEY_BASE")
```

Key configuration categories:

| Category | Settings | Purpose |
|----------|----------|---------|
| **HTTP** | `ip`, `port`, `transport_options` | Listener binding and connection limits |
| **URL** | `host`, `port`, `scheme` | URL generation for links and redirects |
| **PubSub** | `pubsub_server` | [PubSub](@/glossary/pubsub.md) adapter for broadcasting |
| **Secret** | `secret_key_base`, `signing_salt` | Session encryption and LiveView token signing |
| **Render** | `render_errors`, `layout` | Error page rendering configuration |

## Supervision and Process Architecture

The endpoint starts as a supervised child process, managing its own supervision subtree:

```
Application Supervisor
  |-- PrismaticWeb.Endpoint (Supervisor)
  |     |-- Bandit (HTTP Server)
  |     |-- Phoenix.PubSub (Broadcasting)
  |     |-- Phoenix.LiveView.Socket.Pool (LiveView connections)
  |     |-- PrismaticWeb.AgentSocket.Pool (Channel connections)
```

This architecture means the endpoint benefits from OTP's [fault tolerance](@/glossary/fault-tolerance.md) guarantees. If the HTTP server crashes, the endpoint supervisor restarts it. If a single WebSocket connection process crashes, it affects only that client. The endpoint itself remains available throughout, and the supervision tree ensures automatic recovery.

## Multi-Endpoint Patterns

Umbrella applications like Prismatic can run multiple endpoints on different ports, each with independent configuration:

| Endpoint | Port | Purpose | Authentication |
|----------|------|---------|---------------|
| `PrismaticWeb.Endpoint` | 4000 | LiveView dashboard, EASM UI | Session + CSRF |
| `PrismaticApi.Endpoint` | 4004 | REST API, SwaggerUI | [JWT](@/glossary/jwt.md) + [RBAC](@/glossary/rbac.md) |
| `Phoenix.LiveDashboard` | 4000 | System [observability](@/glossary/observability.md) (dev/admin) | Admin session |

This separation ensures that API traffic (high volume, stateless) does not contend with dashboard traffic (lower volume, stateful WebSocket connections) for resources or configuration.

## Best Practices

**Configure Separate Endpoints for Different Concerns**: Use independent endpoints for web dashboards and API gateways, each with their own plug pipelines, authentication mechanisms, and rate limits. This prevents cross-contamination of security policies.

**Enable Gzip Compression for Static Assets**: Configure `Plug.Static` with `gzip: true` and pre-compress assets during build to reduce bandwidth and improve page load times without runtime CPU overhead.

**Use Runtime Configuration for Secrets**: Never hardcode `secret_key_base` or signing salts in compile-time config. Use `config/runtime.exs` with `System.fetch_env!/1` to inject secrets from the deployment environment.

**Order Plugs by Execution Cost**: Place fast, short-circuiting plugs (like health check paths) early in the pipeline, and expensive plugs (like body parsing) later, to minimize wasted work on rejected requests.

## Use Cases

- **Web Dashboard Serving**: Hosting the Prismatic LiveView dashboard with session-based authentication, CSRF protection, and real-time WebSocket connections for the Perimeter EASM interface
- **REST API Gateway**: Serving the auto-introspecting REST API with JWT authentication, request validation against OpenAPI schemas, and Swagger UI documentation
- **Development Hot Reload**: Configuring development-only code reloading and live reload sockets for sub-second feedback during development
- **Multi-Tenant Isolation**: Running multiple endpoints on separate ports with independent security configurations for different user populations

## Related Concepts

- [Phoenix](@/glossary/phoenix.md) - Framework defining the Endpoint behaviour
- [Plug](@/glossary/plug.md) - Composable middleware modules in the endpoint pipeline
- [LiveView](@/glossary/liveview.md) - Real-time UI connected through endpoint socket configuration
- [Channel](@/glossary/channel.md) - Bidirectional communication configured at the endpoint
- [WebSocket](@/glossary/websocket.md) - Transport protocol for real-time endpoint connections
- [PubSub](@/glossary/pubsub.md) - Broadcasting system initialized by the endpoint
- [Supervisor](@/glossary/supervisor.md) - OTP process managing endpoint lifecycle
- [REST API](@/glossary/rest-api.md) - Stateless API served through dedicated endpoint
- [Rate Limiting](@/glossary/rate-limiting.md) - Traffic control applied in endpoint plug pipeline
- [Observability](@/glossary/observability.md) - Telemetry and metrics emitted by endpoint plugs

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture and multi-endpoint design
- [Technologies](@/technologies/_index.md) - Technology stack details
- [Applications](@/apps/_index.md) - Umbrella apps with independent endpoints

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)