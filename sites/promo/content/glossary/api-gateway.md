+++
title = "API Gateway"
weight = 19
[extra]
category = "architecture"
description = "Single entry point that routes, aggregates, and secures API requests to backend services"
related_terms = ["rest-api", "rate-limiting", "jwt", "load-balancing", "openapi"]
+++

## Definition

An API gateway is an infrastructure component that serves as the single entry point for all client requests to a system's backend services. It handles cross-cutting concerns including request routing, authentication, rate limiting, response aggregation, protocol translation, and observability. By centralizing these responsibilities, an API gateway simplifies client interactions and enforces consistent security and operational policies.

## Context in Prismatic

The Prismatic API application (`prismatic_api`, port 4004) functions as the platform's API gateway. It auto-discovers all Prismatic facade modules via Elixir introspection at boot time, registers them in an ETS-backed endpoint registry, and routes incoming requests through a generic dispatch controller. Authentication is handled by `PrismaticWeb.Plugs.APIAuth` with RBAC enforcement, and the full API surface is documented via OpenApiSpex with SwaggerUI at `/api/swaggerui`.

## Key Characteristics

- **Centralized Routing**: Single dispatch controller resolves app/action pairs to module function calls
- **Cross-Cutting Enforcement**: Authentication, authorization, and rate limiting applied uniformly across all endpoints
- **Auto-Discovery**: Zero-configuration endpoint registration via compile-time module introspection

## Related Terms

- [REST API](@/glossary/rest-api.md) - HTTP interface style served through the gateway
- [Rate Limiting](@/glossary/rate-limiting.md) - Traffic control enforced at the gateway level
- [JWT](@/glossary/jwt.md) - Token-based authentication validated by the gateway
- [OpenAPI](@/glossary/openapi.md) - Specification documenting all gateway endpoints

## See Also

- [Architecture](@/architecture/_index.md) - Gateway integration architecture
- [Apps](@/apps/_index.md) - Prismatic API application details
