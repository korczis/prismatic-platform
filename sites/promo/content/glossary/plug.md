+++
title = "Plug"
weight = 15
[extra]
category = "architecture"
description = "Composable module specification for building request processing pipelines in Phoenix web applications."
related_terms = ["phoenix", "openapi", "rbac", "endpoint", "openapi-spec"]
+++

## Definition

Plug is a specification and library for composable modules that process web requests in the Elixir ecosystem. At its core, Plug defines a simple contract: a plug receives a connection struct (`%Plug.Conn{}`), transforms it in some way, and returns the modified connection. This minimal interface -- receive a connection, return a connection -- enables plugs to compose into pipelines where each plug performs a single, focused transformation: parsing request bodies, authenticating users, enforcing rate limits, setting response headers, or any other request/response manipulation.

Plug serves as the foundation for all HTTP processing in the Elixir ecosystem. [Phoenix](@/glossary/phoenix.md) is built entirely on top of Plug -- every Phoenix endpoint, router, pipeline, controller action, and [LiveView](@/glossary/liveview.md) mount passes through a chain of plugs. Understanding Plug is therefore essential for understanding how HTTP requests are processed in any Phoenix application, including the Prismatic Platform's web dashboard and API gateway.

The library provides two plug types: function plugs (simple functions that accept a connection and options) and module plugs (modules implementing `init/1` and `call/2` callbacks). Function plugs are convenient for simple transformations, while module plugs support compile-time initialization for performance-critical operations like parsing configuration, compiling patterns, or pre-computing values that would be expensive to recompute per-request.

## The Plug.Conn Struct

`Plug.Conn` is the central data structure in the Plug ecosystem. It represents the entire state of an HTTP connection -- request data, response data, and metadata -- as an immutable Elixir struct:

```elixir
%Plug.Conn{
  # Request fields (populated from the HTTP request)
  host: "prismatic-prod.fly.dev",
  method: "POST",
  path_info: ["api", "v1", "perimeter", "discover"],
  query_string: "",
  req_headers: [{"content-type", "application/json"}, {"authorization", "Bearer ..."}],
  body_params: %{"domain" => "example.com"},

  # Response fields (set by plugs during processing)
  status: nil,
  resp_headers: [{"cache-control", "max-age=0, private, must-revalidate"}],
  resp_body: nil,

  # Connection state
  state: :unset,          # :unset -> :set -> :sent
  halted: false,          # true if a plug has halted the pipeline

  # Assigns (application-specific data passed between plugs)
  assigns: %{
    current_user: nil,
    request_id: "F3nB8kQ..."
  },

  # Private (framework-internal data)
  private: %{
    phoenix_router: PrismaticWeb.Router,
    phoenix_endpoint: PrismaticWeb.Endpoint
  }
}
```

| Field Category | Key Fields | Description |
|---------------|------------|-------------|
| **Request** | `method`, `path_info`, `req_headers`, `body_params`, `query_params` | Parsed from the incoming HTTP request |
| **Response** | `status`, `resp_headers`, `resp_body` | Set progressively by plugs during processing |
| **State** | `state`, `halted` | Tracks connection lifecycle and pipeline flow control |
| **Assigns** | `assigns` | Application-specific key-value store for passing data between plugs |
| **Private** | `private` | Framework-internal metadata (router, endpoint, etc.) |

The `assigns` field is particularly important -- it serves as the primary mechanism for passing data between plugs in a pipeline. An authentication plug sets `assigns.current_user`, which a subsequent authorization plug reads to make access control decisions.

## Function Plugs

Function plugs are the simplest form: a function that accepts a connection and options, and returns a connection:

```elixir
defmodule PrismaticWeb.Router do
  use PrismaticWeb, :router

  # Function plug defined inline
  pipeline :api do
    plug :accepts, ["json"]
    plug :put_request_id
    plug :log_request
  end

  # Function plug implementation
  defp put_request_id(conn, _opts) do
    request_id = Ecto.UUID.generate()

    conn
    |> Plug.Conn.assign(:request_id, request_id)
    |> Plug.Conn.put_resp_header("x-request-id", request_id)
  end

  defp log_request(conn, _opts) do
    Logger.info("#{conn.method} #{conn.request_path}",
      request_id: conn.assigns.request_id,
      remote_ip: conn.remote_ip |> :inet.ntoa() |> to_string()
    )
    conn
  end
end
```

## Module Plugs

Module plugs implement the `Plug` behaviour with two callbacks: `init/1` (called at compile time for initialization) and `call/2` (called at runtime for each request):

```elixir
defmodule PrismaticWeb.Plugs.APIAuth do
  @moduledoc "Authenticates API requests via Bearer tokens."
  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts) do
    # Called once at compile time -- expensive operations go here
    %{
      token_prefix: Keyword.get(opts, :token_prefix, "Bearer"),
      excluded_paths: Keyword.get(opts, :excluded_paths, ["/api/v1/health"])
    }
  end

  @impl true
  def call(conn, opts) do
    if conn.request_path in opts.excluded_paths do
      conn
    else
      case get_req_header(conn, "authorization") do
        [header] -> authenticate(conn, header, opts)
        _ -> unauthorized(conn)
      end
    end
  end

  defp authenticate(conn, header, opts) do
    case String.split(header, " ", parts: 2) do
      [^opts.token_prefix, token] ->
        case PrismaticAuth.verify_token(token) do
          {:ok, user} -> assign(conn, :current_user, user)
          {:error, _} -> unauthorized(conn)
        end
      _ ->
        unauthorized(conn)
    end
  end

  defp unauthorized(conn) do
    conn
    |> put_status(:unauthorized)
    |> Phoenix.Controller.json(%{error: "Invalid or missing authentication token"})
    |> halt()  # Stop the pipeline -- no further plugs will execute
  end
end
```

The `halt/1` function is critical for security plugs. When a plug calls `halt/1`, it sets `conn.halted = true`, which signals Phoenix to stop executing subsequent plugs in the pipeline. This prevents unauthenticated requests from reaching controllers.

## Pipeline Composition

Phoenix routers organize plugs into named pipelines that are applied to groups of routes:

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
    plug PrismaticWeb.Plugs.RateLimiter, max_requests: 100, window_ms: 60_000
    plug PrismaticWeb.Plugs.RequestLogger
  end

  pipeline :admin do
    plug PrismaticWeb.Plugs.RequireAdmin
    plug PrismaticWeb.Plugs.AuditLogger
  end

  # Routes inherit ALL plugs from pipe_through
  scope "/", PrismaticWeb do
    pipe_through [:browser]
    live "/", DashboardLive
  end

  scope "/admin", PrismaticWeb do
    pipe_through [:browser, :admin]  # Both browser AND admin pipelines
    live "/agents", AdminAgentsLive
  end

  scope "/api/v1", PrismaticAPI do
    pipe_through [:api]
    post "/:app/:action", DispatchController, :dispatch
  end
end
```

Pipelines compose -- a scope can `pipe_through` multiple pipelines, which are concatenated in order. This enables reusable middleware groups that can be mixed and matched for different route categories.

## Plug.Router for Standalone Applications

While most Elixir web applications use Phoenix, `Plug.Router` provides a lightweight alternative for simple HTTP services:

```elixir
defmodule PrismaticHealth.Router do
  use Plug.Router

  plug Plug.Logger
  plug :match
  plug :dispatch

  get "/health" do
    send_resp(conn, 200, Jason.encode!(%{status: "healthy", timestamp: DateTime.utc_now()}))
  end

  get "/ready" do
    case check_readiness() do
      :ok -> send_resp(conn, 200, "ready")
      {:error, reason} -> send_resp(conn, 503, reason)
    end
  end

  match _ do
    send_resp(conn, 404, "not found")
  end
end
```

## Implementation in Prismatic Platform

The Prismatic Platform uses Plug extensively across its [Phoenix](@/glossary/phoenix.md) applications. Custom plugs enforce platform-specific concerns:

| Plug | Application | Purpose |
|------|-------------|---------|
| **APIAuth** | prismatic_api | Bearer token authentication for REST API |
| **RateLimiter** | prismatic_api, prismatic_web | Token bucket [rate limiting](@/glossary/rate-limiting.md) per IP/user |
| **RequestLogger** | prismatic_api | [Structured logging](@/glossary/structured-logging.md) with request metadata |
| **RequireAdmin** | prismatic_web | [RBAC](@/glossary/rbac.md) authorization for admin routes |
| **AuditLogger** | prismatic_web | Immutable audit trail for administrative actions |
| **CORSHeaders** | prismatic_api | Cross-origin resource sharing headers |
| **OpenAPIValidator** | prismatic_api | [OpenAPI](@/glossary/openapi.md) spec request/response validation |
| **TelemetryPlug** | prismatic_web, prismatic_api | Request [metrics](@/glossary/metrics.md) emission |

The API gateway (`prismatic_api`) chains plugs for authentication, RBAC authorization, request validation, and OpenAPI spec enforcement. The web dashboard (`prismatic_web`) uses plug pipelines for session management, CSRF protection, and [LiveView](@/glossary/liveview.md) setup.

## Testing Plugs

Plugs are straightforward to test because they are pure functions over the `Plug.Conn` struct:

```elixir
defmodule PrismaticWeb.Plugs.APIAuthTest do
  use ExUnit.Case, async: true
  use Plug.Test

  alias PrismaticWeb.Plugs.APIAuth

  test "authenticates valid Bearer token" do
    conn =
      conn(:get, "/api/v1/endpoints")
      |> put_req_header("authorization", "Bearer valid_token")
      |> APIAuth.call(APIAuth.init([]))

    refute conn.halted
    assert conn.assigns.current_user != nil
  end

  test "rejects missing authorization header" do
    conn =
      conn(:get, "/api/v1/endpoints")
      |> APIAuth.call(APIAuth.init([]))

    assert conn.halted
    assert conn.status == 401
  end

  test "skips excluded paths" do
    conn =
      conn(:get, "/api/v1/health")
      |> APIAuth.call(APIAuth.init(excluded_paths: ["/api/v1/health"]))

    refute conn.halted
  end
end
```

The `Plug.Test` module provides helper functions (`conn/2`, `put_req_header/3`) for constructing test connections without starting an HTTP server, enabling fast, isolated unit tests.

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Web framework built entirely on Plug
- [Endpoint](@/glossary/endpoint.md) - Phoenix entry point implemented as a plug pipeline
- [OpenAPI](@/glossary/openapi.md) - API specification enforced through validation plugs
- [RBAC](@/glossary/rbac.md) - Access control implemented via authorization plugs
- [Rate Limiting](@/glossary/rate-limiting.md) - Throughput control via rate limiter plugs
- [LiveView](@/glossary/liveview.md) - Server-rendered UI routed through plug pipelines
- [REST API](@/glossary/rest-api.md) - API endpoints protected by plug chains
- [Structured Logging](@/glossary/structured-logging.md) - Request logging implemented as plugs
- [Metrics](@/glossary/metrics.md) - Telemetry emission from plug instrumentation
- [BEAM](@/glossary/beam.md) - VM executing plug pipelines as lightweight processes
- [API Gateway](@/glossary/api-gateway.md) - Gateway pattern implemented with plug pipelines

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
- [JWT](@/glossary/jwt.md) - Token format used in authentication plugs
- [TLS](@/glossary/tls.md) - Transport layer security for plug connections

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)