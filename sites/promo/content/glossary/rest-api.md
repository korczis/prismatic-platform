+++
title = "REST API"
weight = 20
[extra]
category = "technology"
description = "Representational State Transfer architectural style for stateless HTTP service interfaces"
related_terms = ["api-gateway", "openapi", "websocket", "jwt", "rate-limiting"]
+++

## Definition

REST (Representational State Transfer) is an architectural style for designing networked applications using stateless HTTP requests with standard methods (GET, POST, PUT, DELETE) to manipulate resources identified by URIs. RESTful APIs follow conventions for resource naming, status codes, and content negotiation, providing a predictable and cacheable interface for client-server communication.

## Context in Prismatic

The Prismatic API (`prismatic_api` app, port 4004) is an auto-introspecting REST gateway that discovers all public functions across Prismatic facade modules at boot time and exposes them as OpenAPI 3.0 documented endpoints. The generic dispatch controller resolves `{app, action}` tuples to module function calls, with GET for 0-2 parameter queries and POST for commands. SwaggerUI is available at `/api/swaggerui`.

## Key Characteristics

- **Stateless Operations**: Each request contains all information needed for processing without server-side session state
- **Resource-Oriented**: URLs represent resources; HTTP methods define operations on those resources
- **Auto-Discovery**: Prismatic's API endpoints are discovered via Elixir introspection, requiring zero manual configuration

## Related Terms

- [API Gateway](@/glossary/api-gateway.md) - Entry point routing and aggregating API requests
- [OpenAPI](@/glossary/openapi.md) - Specification standard documenting REST APIs
- [JWT](@/glossary/jwt.md) - Token-based authentication for stateless API access
- [Rate Limiting](@/glossary/rate-limiting.md) - Protection against API abuse and overload

## See Also

- [Architecture](@/architecture/_index.md) - API architecture design
- [Apps](@/apps/_index.md) - Prismatic API application
