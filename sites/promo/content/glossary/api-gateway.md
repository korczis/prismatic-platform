+++
title = "API Gateway"
weight = 19
[extra]
category = "architecture"
description = "Single entry point that routes, aggregates, and secures API requests to backend services"
related_terms = ["rest-api", "rate-limiting", "jwt", "load-balancing", "openapi", "rbac", "plug", "oauth2"]
+++

## Definition

An API gateway is an infrastructure component that serves as the single entry point for all client requests to a system's backend services. It handles cross-cutting concerns including request routing, authentication, authorization, rate limiting, response aggregation, protocol translation, request/response transformation, and observability. By centralizing these responsibilities in a single layer, an API gateway simplifies client interactions and enforces consistent security and operational policies across all endpoints.

The API gateway pattern emerged from the microservices architectural style, where decomposing a monolithic application into many services creates a challenge for clients: instead of communicating with one server, clients would need to know about and manage connections to dozens of services. The gateway abstracts this complexity, presenting a unified API surface while routing requests to the appropriate backend service. This decoupling allows backend services to evolve independently -- services can be split, merged, or replaced without affecting client integrations.

Beyond simple routing, modern API gateways provide sophisticated capabilities including request validation (ensuring payloads conform to schema definitions before they reach backend services), response transformation (adapting internal data formats to client expectations), circuit breaking (preventing cascading failures when downstream services degrade), and API versioning (supporting multiple API versions simultaneously). These capabilities make the API gateway a critical piece of production infrastructure that directly impacts security posture, reliability, and developer experience.

## Core Responsibilities

An API gateway centralizes several cross-cutting concerns that would otherwise be duplicated across every backend service:

| Responsibility | Description | Benefit |
|---------------|-------------|---------|
| **Request Routing** | Maps incoming paths to backend services | Clients interact with a single endpoint |
| **Authentication** | Validates [JWT](@/glossary/jwt.md) tokens and API keys | Consistent auth across all services |
| **Authorization** | Enforces [RBAC](@/glossary/rbac.md) policies per endpoint | Centralized permission management |
| **[Rate Limiting](@/glossary/rate-limiting.md)** | Throttles requests per client/endpoint | Prevents abuse and resource exhaustion |
| **Request Validation** | Validates payloads against [OpenAPI](@/glossary/openapi.md) schemas | Malformed requests rejected early |
| **Response Transformation** | Adapts internal formats to client expectations | Backend independence from API contract |
| **Protocol Translation** | Bridges HTTP to WebSocket, gRPC, etc. | Multi-protocol support from single entry |
| **[Observability](@/glossary/observability.md)** | Logs, metrics, and traces for all traffic | Unified monitoring and debugging |
| **CORS Management** | Cross-origin resource sharing headers | Consistent browser security policies |
| **Caching** | Response caching for frequently accessed data | Reduced backend load and latency |

## Gateway Architecture Patterns

API gateways can be implemented following several architectural patterns, each suited to different deployment contexts:

| Pattern | Description | Use Case | Trade-offs |
|---------|-------------|----------|------------|
| **Edge Gateway** | Single gateway at the network edge | Small-medium APIs | Simple but can become bottleneck |
| **Backend for Frontend (BFF)** | Per-client-type gateway | Mobile + Web + API clients | Optimal per-client but higher ops cost |
| **Federated Gateway** | Gateway-per-domain with federation | Microservices at scale | Team autonomy but coordination overhead |
| **Sidecar Proxy** | Per-service proxy (Envoy, Istio) | Service mesh architectures | Fine-grained control but complex |
| **Auto-Introspecting** | Self-discovering endpoint registry | Convention-over-configuration | Zero-config but requires conventions |

The Prismatic Platform implements the auto-introspecting pattern, where the gateway discovers available endpoints at boot time through Elixir module introspection rather than requiring manual route configuration.

## Auto-Introspecting Gateway Design

The Prismatic API gateway (`prismatic_api`, port 4004) implements a unique auto-introspecting architecture that eliminates manual endpoint registration:

```
Boot Time:
  Scanner ─────> Module.concat(Prismatic*) ─────> Code.fetch_docs/1
     |                                                    |
     |           Code.Typespec.fetch_specs/1 <────────────┘
     |                     |
     v                     v
  Registry (ETS) <── TypeMapper ──> OpenApiSpex Schema
     |                                      |
     v                                      v
  DispatchController                   ApiSpec ──> SwaggerUI

Runtime:
  Request ──> Router ──> APIAuth ──> RateLimiter ──> DispatchController
                                                          |
                                                   Registry.lookup(app, action)
                                                          |
                                                   safe_apply(Module, :function, args)
                                                          |
                                                   JSON Response
```

The scanner examines all compiled modules matching the `Prismatic*` namespace, extracting public functions with their documentation (`Code.fetch_docs/1`) and type specifications (`Code.Typespec.fetch_specs/1`). These are registered in an ETS-backed endpoint registry and automatically mapped to OpenAPI schema definitions through the TypeMapper.

```elixir
# Auto-discovery scanner
defmodule PrismaticApi.Scanner do
  @moduledoc "Boot-time scanner that discovers all Prismatic facade modules"

  @spec discover_endpoints() :: [endpoint()]
  def discover_endpoints do
    :code.all_loaded()
    |> Enum.filter(fn {module, _} -> facade_module?(module) end)
    |> Enum.flat_map(&extract_endpoints/1)
    |> Enum.each(&register_endpoint/1)
  end

  defp facade_module?(module) do
    module_name = Atom.to_string(module)
    String.starts_with?(module_name, "Elixir.Prismatic") and
      not String.contains?(module_name, ".Impl.") and
      has_public_functions?(module)
  end

  defp extract_endpoints({module, _}) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, _, _, docs} ->
        docs
        |> Enum.filter(&public_function?/1)
        |> Enum.map(&build_endpoint(module, &1))

      _ -> []
    end
  end
end
```

## Request Pipeline

The Prismatic API gateway processes every request through a [Plug](@/glossary/plug.md) pipeline that enforces security and operational policies:

| Stage | Plug | Responsibility | Failure Response |
|-------|------|---------------|-----------------|
| 1 | `Plug.SSL` | Force HTTPS, [TLS](@/glossary/tls.md) enforcement | 301 redirect to HTTPS |
| 2 | `Plug.Parsers` | Parse JSON/form request bodies | 400 Bad Request |
| 3 | `PrismaticWeb.Plugs.RequestId` | Assign unique request ID for tracing | (never fails) |
| 4 | `PrismaticWeb.Plugs.APIAuth` | Validate JWT, extract user context | 401 Unauthorized |
| 5 | `PrismaticWeb.Plugs.RequireRole` | Check RBAC role requirements | 403 Forbidden |
| 6 | `PrismaticWeb.Plugs.RateLimiter` | Enforce per-client rate limits | 429 Too Many Requests |
| 7 | `PrismaticApi.DispatchController` | Route to backend function | 404 Not Found / 500 Error |

```elixir
# Gateway router with plug pipeline
defmodule PrismaticApi.Router do
  use PrismaticApi, :router

  pipeline :api_gateway do
    plug :accepts, ["json"]
    plug PrismaticWeb.Plugs.RequestId
    plug PrismaticWeb.Plugs.APIAuth
    plug PrismaticWeb.Plugs.RequireRole, minimum: :viewer
    plug PrismaticWeb.Plugs.RateLimiter,
      by: :token_sub,
      limits: [
        {60, :second, 100},     # 100 requests per minute
        {3600, :second, 5000}   # 5000 requests per hour
      ]
  end

  # Public endpoints (no auth required)
  scope "/api/v1", PrismaticApi do
    pipe_through :api
    get "/health", HealthController, :check
    get "/endpoints", EndpointController, :index
  end

  # Authenticated endpoints
  scope "/api/v1", PrismaticApi do
    pipe_through [:api, :api_gateway]
    get "/:app/:action", DispatchController, :dispatch
    post "/:app/:action", DispatchController, :dispatch
  end

  # OpenAPI and documentation
  scope "/api" do
    pipe_through :api
    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  end
end
```

## OpenAPI Integration

The gateway automatically generates a complete [OpenAPI](@/glossary/openapi.md) 3.0 specification from discovered endpoints. The TypeMapper converts Elixir `@spec` AST into JSON Schema definitions:

| Elixir Type | OpenAPI Schema | Notes |
|-------------|---------------|-------|
| `String.t()` | `{type: "string"}` | Direct mapping |
| `integer()` | `{type: "integer"}` | Direct mapping |
| `boolean()` | `{type: "boolean"}` | Direct mapping |
| `float()` | `{type: "number", format: "float"}` | Format annotation |
| `[String.t()]` | `{type: "array", items: {type: "string"}}` | Array wrapper |
| `map()` | `{type: "object"}` | Generic object |
| `Date.t()` | `{type: "string", format: "date"}` | Format annotation |
| `DateTime.t()` | `{type: "string", format: "date-time"}` | ISO 8601 |
| `{:ok, term()} \| {:error, term()}` | Response schemas (200/400) | Tagged tuple decomposition |

The generated specification powers an interactive SwaggerUI at `/api/swaggerui`, enabling developers to explore and test all discovered endpoints without writing client code.

## Context in Prismatic

The Prismatic API application (`prismatic_api`, port 4004) functions as the platform's API gateway. It auto-discovers all Prismatic facade modules via Elixir introspection at boot time, registers them in an ETS-backed endpoint registry, and routes incoming requests through a generic dispatch controller. Authentication is handled by `PrismaticWeb.Plugs.APIAuth` with [RBAC](@/glossary/rbac.md) enforcement, and the full API surface is documented via OpenApiSpex with SwaggerUI at `/api/swaggerui`.

Key gateway routes:

| Route | Method | Auth Required | Description |
|-------|--------|---------------|-------------|
| `/api/v1/health` | GET | No | Health check endpoint |
| `/api/v1/endpoints` | GET | No | List all discovered endpoints |
| `/api/v1/:app/:action` | GET | Yes | Generic dispatch (0-2 params) |
| `/api/v1/:app/:action` | POST | Yes | Generic dispatch (3+ params) |
| `/api/openapi` | GET | No | OpenAPI 3.0 JSON specification |
| `/api/swaggerui` | GET | No | Interactive API documentation |

The dispatch controller resolves `{app, action}` pairs to `{module, function}` through the ETS registry and invokes the target function with `safe_apply/3`, which wraps the call in error handling and telemetry instrumentation.

## Security Architecture

The gateway serves as the security perimeter for all API access:

| Security Layer | Implementation | Protection |
|---------------|----------------|------------|
| **Transport** | [TLS](@/glossary/tls.md) 1.3, HSTS, force_ssl | Encryption in transit |
| **Authentication** | [JWT](@/glossary/jwt.md) validation via Guardian | Identity verification |
| **Authorization** | [RBAC](@/glossary/rbac.md) plug middleware | Permission enforcement |
| **Rate Limiting** | Token bucket per client/endpoint | DoS protection |
| **Input Validation** | OpenAPI schema validation | Injection prevention |
| **CORS** | Strict origin whitelist | Cross-origin protection |
| **Logging** | Structured JSON with request ID | Audit trail |

All security decisions are made at the gateway level, ensuring that backend services never receive unauthenticated, unauthorized, or malformed requests. This "zero trust at the edge" approach simplifies backend service security because services can trust that requests passing through the gateway have been validated.

## Monitoring and Observability

The gateway emits comprehensive telemetry for monitoring and debugging:

| Metric | Type | Description |
|--------|------|-------------|
| `api.request.duration` | Histogram | End-to-end request latency |
| `api.request.count` | Counter | Total requests by status code |
| `api.auth.failure` | Counter | Authentication failures by reason |
| `api.rate_limit.exceeded` | Counter | Rate limit rejections by client |
| `api.dispatch.duration` | Histogram | Backend function execution time |
| `api.error.count` | Counter | Errors by type and endpoint |

## Related Terms

- [REST API](@/glossary/rest-api.md) - HTTP interface style served through the gateway
- [Rate Limiting](@/glossary/rate-limiting.md) - Traffic control enforced at the gateway level
- [JWT](@/glossary/jwt.md) - Token-based authentication validated by the gateway
- [RBAC](@/glossary/rbac.md) - Role-based authorization enforced at the gateway
- [OAuth2](@/glossary/oauth2.md) - Token issuance and validation through the gateway
- [OpenAPI](@/glossary/openapi.md) - Specification documenting all gateway endpoints
- [Plug](@/glossary/plug.md) - Elixir middleware composing the gateway pipeline
- [TLS](@/glossary/tls.md) - Transport encryption terminated at the gateway
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Resilience pattern protecting backend services
- [Observability](@/glossary/observability.md) - Monitoring and tracing through gateway telemetry

## See Also

- [Architecture](@/architecture/_index.md) - Gateway integration architecture
- [Apps](@/apps/_index.md) - Prismatic API application details
- [Technologies](@/technologies/_index.md) - Phoenix, Plug, and OpenApiSpex

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)