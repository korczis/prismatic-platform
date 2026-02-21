+++
title = "REST API"
weight = 20
[extra]
category = "technology"
description = "Representational State Transfer architectural style for stateless HTTP service interfaces with resource-oriented URLs and standard HTTP methods."
related_terms = ["api-gateway", "openapi", "plug", "phoenix", "jwt", "rate-limiting", "rbac", "graphql", "endpoint", "websocket"]
+++

## Definition

REST (Representational State Transfer) is an architectural style for designing networked applications, defined by Roy Fielding in his 2000 doctoral dissertation. RESTful APIs use standard HTTP methods (GET, POST, PUT, PATCH, DELETE) to perform operations on resources identified by URLs, following a set of constraints that promote scalability, simplicity, and reliability. The six REST constraints are: client-server separation, statelessness (each request contains all information needed for processing), cacheability (responses declare whether they can be cached), layered system (intermediaries like load balancers and CDNs are transparent), uniform interface (standardized resource interaction), and optional code-on-demand (servers can extend client functionality with executable code).

The statelessness constraint is particularly significant for distributed systems: because no server-side session state is maintained between requests, any server instance can handle any request, enabling horizontal scaling through [load balancing](@/glossary/load-balancing.md) without sticky sessions. Each request carries its own authentication token (typically a [JWT](@/glossary/jwt.md)), request context, and parameters. This makes REST APIs naturally suited to cloud deployments, microservice architectures, and edge computing where requests may be handled by different instances on successive calls.

REST APIs follow conventions for resource naming (plural nouns for collections: `/api/v1/assets`, singular with ID for items: `/api/v1/assets/123`), HTTP status codes (200 for success, 201 for creation, 400 for client error, 404 for not found, 500 for server error), content negotiation (Accept and Content-Type headers), and hypermedia controls (HATEOAS -- links in responses that describe available actions). While few APIs implement full HATEOAS, the resource-oriented URL structure and standard method semantics have become the dominant pattern for web service interfaces.

## Context in Prismatic

The Prismatic API (`prismatic_api` app, port 4004) is an auto-introspecting REST gateway that discovers all public functions across `Prismatic*` facade modules at boot time and exposes them as [OpenAPI](@/glossary/openapi.md) 3.0 documented endpoints. This approach eliminates manual route configuration -- when a new public function is added to any Prismatic facade module, it automatically becomes available as a REST endpoint after the next boot. The generic dispatch controller resolves `{app, action}` tuples to `module.function(args)` calls, using GET for 0-2 parameter queries and POST for commands with larger payloads.

The API is built on [Phoenix](@/glossary/phoenix.md) with a dedicated [Endpoint](@/glossary/endpoint.md) on port 4004, separating API traffic from the [LiveView](@/glossary/liveview.md) dashboard on port 4000. Authentication uses [JWT](@/glossary/jwt.md) tokens validated through `PrismaticWeb.Plugs.APIAuth`, with [RBAC](@/glossary/rbac.md) (Role-Based Access Control) governing endpoint permissions. [Rate limiting](@/glossary/rate-limiting.md) protects against abuse, and all endpoints are documented through OpenApiSpex with SwaggerUI available at `/api/swaggerui`.

## HTTP Methods and Resource Operations

REST maps CRUD operations to HTTP methods with standardized semantics:

| HTTP Method | CRUD | Idempotent | Safe | Example |
|-------------|------|-----------|------|---------|
| **GET** | Read | Yes | Yes | `GET /api/v1/assets` |
| **POST** | Create | No | No | `POST /api/v1/perimeter/discover` |
| **PUT** | Replace | Yes | No | `PUT /api/v1/assets/123` |
| **PATCH** | Partial Update | No* | No | `PATCH /api/v1/assets/123` |
| **DELETE** | Delete | Yes | No | `DELETE /api/v1/assets/123` |
| **HEAD** | Metadata | Yes | Yes | `HEAD /api/v1/assets` |
| **OPTIONS** | Capabilities | Yes | Yes | `OPTIONS /api/v1/assets` |

*PATCH can be made idempotent with conditional headers (If-Match).

[Idempotency](@/glossary/idempotency.md) is critical for reliability -- idempotent operations can be safely retried on network failure without creating duplicate resources or applying changes twice.

## Prismatic Auto-Introspecting API Architecture

The Prismatic API's automatic endpoint discovery eliminates boilerplate:

```
Boot Time:
  Scanner.scan_modules()
    --> Finds all Prismatic* facade modules
    --> Code.fetch_docs/1 extracts documentation
    --> Code.Typespec.fetch_specs/1 extracts @spec types
    --> Module.__info__(:functions) lists public functions
    --> TypeMapper converts Elixir types to OpenAPI schemas
    --> Registry (ETS) stores endpoint metadata
    --> ApiSpec generates OpenAPI 3.0 specification

Request Time:
  GET /api/v1/perimeter/discover?domain=example.com
    --> DispatchController.call(conn, %{app: "perimeter", action: "discover"})
    --> Registry.lookup("perimeter", "discover")
    --> safe_apply(PrismaticPerimeter, :discover, ["example.com"])
    --> JSON response with OpenAPI-compliant structure
```

```elixir
defmodule PrismaticApi.DispatchController do
  @moduledoc "Generic REST dispatch controller for auto-discovered endpoints."
  use PrismaticApi, :controller

  @spec call(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def call(conn, %{"app" => app, "action" => action}) do
    with {:ok, endpoint} <- Registry.lookup(app, action),
         {:ok, args} <- extract_args(conn, endpoint),
         {:ok, result} <- safe_apply(endpoint.module, endpoint.function, args) do
      conn
      |> put_status(200)
      |> json(%{data: result, meta: %{endpoint: "#{app}/#{action}"}})
    else
      {:error, :not_found} -> send_error(conn, 404, "Endpoint not found")
      {:error, :bad_request, msg} -> send_error(conn, 400, msg)
      {:error, reason} -> send_error(conn, 500, inspect(reason))
    end
  end
end
```

## HTTP Status Codes

REST APIs communicate outcomes through standardized status codes:

| Range | Category | Common Codes | Prismatic Usage |
|-------|----------|-------------|----------------|
| **2xx** | Success | 200 OK, 201 Created, 204 No Content | Successful operations |
| **3xx** | Redirection | 301 Moved, 304 Not Modified | API versioning, caching |
| **4xx** | Client Error | 400 Bad Request, 401 Unauthorized, 403 Forbidden, 404 Not Found, 429 Too Many Requests | Validation, auth, rate limiting |
| **5xx** | Server Error | 500 Internal, 502 Bad Gateway, 503 Unavailable | Application errors, overload |

```elixir
# Prismatic API error response format
%{
  "error" => %{
    "code" => "ASSET_NOT_FOUND",
    "message" => "Asset with ID 'abc123' does not exist",
    "details" => %{
      "asset_id" => "abc123",
      "suggestion" => "Use GET /api/v1/assets to list available assets"
    }
  },
  "meta" => %{
    "request_id" => "req_7f8a9b2c",
    "timestamp" => "2026-02-14T10:30:00Z"
  }
}
```

## API Versioning

The Prismatic API uses URL-based versioning for clarity and cache-friendliness:

| Strategy | Example | Pros | Cons |
|----------|---------|------|------|
| **URL Path** (used) | `/api/v1/assets` | Clear, cacheable, easy routing | URL pollution |
| **Header** | `Accept: application/vnd.prismatic.v1+json` | Clean URLs | Hidden, harder to test |
| **Query Parameter** | `/api/assets?version=1` | Simple | Not RESTful, cache issues |

## OpenAPI Integration

The Prismatic API generates a complete [OpenAPI](@/glossary/openapi.md) 3.0 specification from Elixir typespecs:

```elixir
defmodule PrismaticApi.TypeMapper do
  @moduledoc "Maps Elixir @spec AST to OpenAPI JSON Schema."

  @spec elixir_to_openapi(term()) :: map()
  def elixir_to_openapi({:type, _, :binary, []}) do
    %{"type" => "string"}
  end

  def elixir_to_openapi({:type, _, :integer, []}) do
    %{"type" => "integer"}
  end

  def elixir_to_openapi({:type, _, :float, []}) do
    %{"type" => "number", "format" => "float"}
  end

  def elixir_to_openapi({:type, _, :boolean, []}) do
    %{"type" => "boolean"}
  end

  def elixir_to_openapi({:type, _, :map, fields}) do
    %{"type" => "object", "properties" => map_fields(fields)}
  end
end
```

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/v1/health` | GET | Health check with dependency status |
| `/api/v1/endpoints` | GET | List all discovered API endpoints |
| `/api/v1/:app/:action` | GET/POST | Generic dispatch to Prismatic functions |
| `/api/openapi` | GET | OpenAPI 3.0 JSON specification |
| `/api/swaggerui` | GET | Interactive Swagger UI documentation |

## Authentication and Authorization

REST API security in Prismatic uses a layered approach:

| Layer | Mechanism | Implementation |
|-------|-----------|---------------|
| **Transport** | [TLS](@/glossary/tls.md) encryption | Fly.io edge TLS termination |
| **Authentication** | [JWT](@/glossary/jwt.md) bearer tokens | `APIAuth` [Plug](@/glossary/plug.md) in endpoint pipeline |
| **Authorization** | [RBAC](@/glossary/rbac.md) role checks | Per-endpoint permission verification |
| **Rate Limiting** | Token bucket per client | [Rate Limiting](@/glossary/rate-limiting.md) plug |
| **Input Validation** | OpenApiSpex schema validation | Request body/params validation |

```elixir
# API authentication plug pipeline
pipeline :api do
  plug :accepts, ["json"]
  plug PrismaticWeb.Plugs.APIAuth      # JWT verification
  plug PrismaticWeb.Plugs.RateLimiter  # Per-client rate limiting
  plug OpenApiSpex.Plug.CastAndValidate  # Schema validation
end
```

## REST vs. GraphQL

The Prismatic Platform offers both REST and [GraphQL](@/glossary/graphql.md) interfaces:

| Feature | REST API | GraphQL |
|---------|---------|---------|
| **Endpoint Structure** | Multiple URLs, one per resource | Single endpoint `/graphql` |
| **Data Fetching** | Fixed response shape per endpoint | Client specifies exact fields |
| **Over-fetching** | Common (returns full resource) | None (precise field selection) |
| **Under-fetching** | Requires multiple requests | Single query for nested data |
| **Caching** | HTTP cache headers, CDN-friendly | Application-level caching required |
| **Versioning** | URL-based (`/v1/`, `/v2/`) | Schema evolution, deprecation |
| **Documentation** | [OpenAPI](@/glossary/openapi.md) / Swagger | Introspection schema |
| **Real-time** | Polling or [WebSocket](@/glossary/websocket.md) | Subscriptions |
| **Prismatic Use** | Auto-introspecting generic dispatch | Complex intelligence queries |

## Pagination, Filtering, and Sorting

REST APIs handle large collections through standardized query patterns:

```
# Cursor-based pagination (preferred for real-time data)
GET /api/v1/assets?after=eyJpZCI6MTIzfQ&limit=50

# Offset-based pagination (simpler, less stable)
GET /api/v1/assets?offset=100&limit=50

# Filtering
GET /api/v1/assets?type=domain&risk_score_gte=7.5

# Sorting
GET /api/v1/assets?sort=-risk_score,created_at

# Combined
GET /api/v1/assets?type=domain&sort=-risk_score&limit=20&after=abc123
```

| Pattern | Implementation | Trade-off |
|---------|---------------|-----------|
| **Cursor Pagination** | Encode last-seen ID in opaque cursor | Stable under inserts, no count |
| **Offset Pagination** | SQL OFFSET/LIMIT | Simple, but skips on insert |
| **Keyset Pagination** | WHERE id > last_id | Fast, stable, no deep pages |

## Related Terms

- [OpenAPI](@/glossary/openapi.md) - Specification standard documenting REST APIs
- [API Gateway](@/glossary/api-gateway.md) - Entry point routing and aggregating API requests
- [Plug](@/glossary/plug.md) - Composable middleware for request processing
- [Phoenix](@/glossary/phoenix.md) - Framework powering the REST API server
- [JWT](@/glossary/jwt.md) - Token-based authentication for stateless API access
- [RBAC](@/glossary/rbac.md) - Role-based access control for API endpoints
- [Rate Limiting](@/glossary/rate-limiting.md) - Protection against API abuse
- [GraphQL](@/glossary/graphql.md) - Alternative query language for flexible data fetching
- [Endpoint](@/glossary/endpoint.md) - Phoenix entry point for API request handling
- [Idempotency](@/glossary/idempotency.md) - Safe retry semantics for HTTP methods

## See Also

- [prismatic_api](../../../apps/prismatic_api/README.md) -- Auto-introspecting REST gateway on port 4004
- [prismatic_web](../../../apps/prismatic_web/README.md) -- Web application with REST controller endpoints
- [prismatic_auth](../../../apps/prismatic_auth/README.md) -- JWT authentication for API access
- [Architecture](@/architecture/_index.md) -- API architecture design
- [Applications](@/apps/_index.md) -- Prismatic API application details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)