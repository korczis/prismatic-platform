+++
title = "OpenAPI"
weight = 40
[extra]
category = "api"
description = "Specification standard for describing REST APIs in machine-readable format, enabling automatic documentation generation, client SDK creation, and API validation."
related_terms = ["aiad", "otp", "graphql", "openapi-spec", "plug"]
+++

## Definition

OpenAPI (formerly Swagger) is an industry-standard specification for describing RESTful APIs in a language-agnostic, machine-readable format (JSON or YAML). An OpenAPI specification defines available endpoints, request/response schemas, authentication methods, and operational metadata, enabling automatic generation of documentation, client SDKs, server stubs, and validation middleware.

The OpenAPI ecosystem includes tools for visual documentation (Swagger UI, Redoc), code generation (OpenAPI Generator), testing (Dredd, Schemathesis), and design-first API development.

## Context in Prismatic

The `prismatic_api` application uses OpenApiSpex to automatically generate an OpenAPI 3.0 specification from its discovered endpoints. The API auto-discovers all public functions across `Prismatic*` facade modules, maps Elixir `@spec` type annotations to JSON Schema types, and serves the complete specification at `/api/openapi`. Interactive documentation is available at `/api/swaggerui`.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Specification** | YAML/JSON document describing API structure |
| **Schema Types** | JSON Schema for request/response validation |
| **Operations** | HTTP method + path combinations with parameters |
| **Documentation** | Swagger UI / Redoc for interactive API exploration |
| **Code Generation** | Client SDKs and server stubs from spec |
| **Versioning** | API versioning through spec metadata |

## Related Terms

- [AIAD](@/glossary/aiad.md) - Agent specifications exposed through OpenAPI
- [OTP](@/glossary/otp.md) - Runtime serving the OpenAPI specification

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
