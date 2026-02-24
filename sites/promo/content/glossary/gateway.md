+++
title = "Gateway"
description = "An API gateway serves as the single entry point for client requests, handling routing, authentication, rate limiting, load balancing, and protocol translation between clients and backend services."
weight = 50

[extra]
category = "architecture"
tags = ["gateway", "api-gateway", "routing", "authentication", "rate-limiting", "load-balancing", "proxy", "microservices", "openapi", "rest"]
date_created = "2026-02-23"
date_updated = "2026-02-23"
difficulty = "intermediate"
audience = ["architects", "developers", "devops-engineers", "api-designers"]
related_terms = ["api", "rest", "authentication", "rate-limiting", "load-balancer", "reverse-proxy", "openapi"]
key_concepts = ["request-routing", "authentication", "rate-limiting", "protocol-translation", "request-aggregation"]
platforms = ["prismatic-api", "phoenix", "beam", "plug"]
prerequisites = ["http-fundamentals", "rest-api-design", "distributed-systems"]
use_cases = ["api-management", "microservice-routing", "authentication-centralization", "traffic-management", "api-versioning"]
complexity = "medium"
stability = "mature"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
word_count = 1050
date_modified = "2026-02-23"
keywords = ["Gateway", "API Gateway", "routing", "glossary", "Prismatic Platform"]
quality_score = 80
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Gateway - Prismatic Platform"
+++

## Definition and Overview

An API gateway is a server that acts as the single entry point for a group of backend services, providing a unified interface for external clients while handling cross-cutting concerns such as authentication, authorization, rate limiting, request routing, load balancing, protocol translation, and response caching. The gateway pattern decouples client-facing API design from internal service architecture, enabling backend services to evolve independently while maintaining a stable external API contract.

API gateways solve several architectural challenges that emerge as applications grow beyond monolithic designs. Without a gateway, each client must know the addresses and APIs of individual backend services, authenticate separately with each service, and handle cross-cutting concerns like retry logic and circuit breaking independently. A gateway centralizes these responsibilities, reducing client complexity and providing a single point for security enforcement, monitoring, and traffic management.

The pattern has roots in the facade design pattern from object-oriented programming and the integration layer pattern from enterprise application integration. Modern API gateways range from simple reverse proxies with authentication (Nginx, Caddy) to full-featured API management platforms (Kong, AWS API Gateway, Apigee) with developer portals, analytics, and lifecycle management. The Prismatic Platform implements a gateway through the PrismaticAPI application, which auto-discovers backend functions and exposes them through a unified OpenAPI-documented REST interface.

## Technical Deep Dive

### Gateway Responsibilities

| Responsibility | Description | Implementation |
|---------------|-------------|----------------|
| **Request Routing** | Direct requests to appropriate backend service | URL pattern matching, path-based routing |
| **Authentication** | Verify client identity (API keys, JWT, OAuth) | Plug pipeline, token validation |
| **Authorization** | Enforce access control policies | RBAC, scope validation |
| **Rate Limiting** | Prevent abuse, enforce usage quotas | Token bucket, sliding window |
| **Load Balancing** | Distribute requests across service instances | Round-robin, least connections |
| **Protocol Translation** | Convert between client and service protocols | REST to gRPC, HTTP to WebSocket |
| **Request/Response Transform** | Modify headers, payloads, formats | JSON mapping, field filtering |
| **Caching** | Cache frequent responses | ETS cache, HTTP cache headers |
| **Monitoring** | Track latency, errors, throughput | Telemetry, structured logging |
| **Circuit Breaking** | Prevent cascade failures | Open/half-open/closed states |

### Gateway Patterns

| Pattern | Description | Use Case |
|---------|-------------|----------|
| **Routing Gateway** | Simple request forwarding based on URL | Microservice routing |
| **Aggregation Gateway** | Combines responses from multiple services | Mobile BFF (Backend for Frontend) |
| **Offloading Gateway** | Handles cross-cutting concerns only | Security, logging centralization |
| **Translation Gateway** | Protocol and format conversion | Legacy integration |

### Gateway vs Reverse Proxy

| Feature | Reverse Proxy | API Gateway |
|---------|--------------|-------------|
| **Routing** | Simple path/host routing | Complex routing with transformations |
| **Authentication** | Basic (HTTP auth, IP) | Full (JWT, OAuth, API keys, RBAC) |
| **Rate Limiting** | Basic or none | Sophisticated per-client quotas |
| **API Documentation** | None | OpenAPI, developer portal |
| **Protocol Translation** | Limited | Full (REST, gRPC, GraphQL, WebSocket) |
| **Monitoring** | Access logs | Detailed analytics, per-endpoint metrics |

## Architecture and Implementation

Gateway architecture in the Prismatic Platform follows a plug-based pipeline model where each cross-cutting concern is implemented as an independent plug that can be composed into request processing pipelines. The request flows through authentication, authorization, rate limiting, and validation plugs before reaching the dispatch controller, which routes to the appropriate backend function.

The auto-introspection architecture of PrismaticAPI is distinctive: rather than manually configuring routes, the gateway scans all `Prismatic*` facade modules at boot time, discovers their public functions, maps Elixir type specifications to OpenAPI schemas, and exposes every function as a REST endpoint. This eliminates the common gateway maintenance burden of keeping route configurations synchronized with backend service APIs.

The dispatch layer uses a generic controller that resolves `{app, action}` URL parameters to `{module, function}` pairs, validates request parameters against the discovered type specifications, and calls the backend function with safe argument application. This approach provides a uniform API surface while delegating actual business logic to the underlying umbrella applications.

## Usage in Prismatic Platform

The PrismaticAPI application (port 4004) serves as the platform's API gateway, auto-discovering and exposing all Prismatic facade functions.

```elixir
defmodule PrismaticApi.Gateway do
  @moduledoc """
  API gateway core providing request routing, authentication,
  rate limiting, and dispatch to backend Prismatic modules.
  Auto-discovers all Prismatic* facade functions at boot.
  """

  alias PrismaticApi.{Scanner, Registry, Dispatcher}

  @spec discover_endpoints() :: {:ok, non_neg_integer()}
  def discover_endpoints do
    endpoints =
      Scanner.scan_prismatic_modules()
      |> Enum.flat_map(&Scanner.extract_functions/1)
      |> Enum.map(&Scanner.build_endpoint_spec/1)

    Registry.register_all(endpoints)
    {:ok, length(endpoints)}
  end

  @spec dispatch(String.t(), String.t(), map()) :: {:ok, term()} | {:error, term()}
  def dispatch(app, action, params) do
    with {:ok, endpoint} <- Registry.lookup(app, action),
         {:ok, args} <- Dispatcher.validate_params(endpoint, params),
         {:ok, result} <- Dispatcher.safe_apply(endpoint.module, endpoint.function, args) do
      {:ok, result}
    end
  end

  @spec list_endpoints() :: list(map())
  def list_endpoints do
    Registry.all()
    |> Enum.map(fn endpoint ->
      %{
        app: endpoint.app,
        action: endpoint.action,
        method: endpoint.http_method,
        path: "/api/v1/#{endpoint.app}/#{endpoint.action}",
        params: endpoint.param_specs,
        description: endpoint.doc
      }
    end)
  end
end
```

The gateway provides endpoints at `/api/v1/:app/:action` for all discovered functions, with full OpenAPI 3.0 documentation at `/api/openapi` and interactive SwaggerUI at `/api/swaggerui`. Authentication is handled through the `PrismaticWeb.Plugs.APIAuth` plug, which supports Bearer tokens and API keys.

## Cross-References

- [API](@/glossary/api.md) -- Application Programming Interface fundamentals
- [REST](@/glossary/rest.md) -- Architectural style for API design
- [Authentication](@/glossary/authentication.md) -- Identity verification at the gateway
- [Rate Limiting](@/glossary/rate-limiting.md) -- Traffic management at the gateway
- **Health Check** -- Gateway health monitoring
- **Livebooks**: `api_integration/` notebooks demonstrate gateway usage patterns
- **Academy**: APISecurityAnalysis topic covers gateway security

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
