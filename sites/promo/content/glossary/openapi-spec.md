+++
title = "OpenAPI Specification"
weight = 10
[extra]
description = "REST API documentation standard (v3.0) used for auto-generated API specs"
category = "architecture"
abbreviation = "OAS"
related_app = "prismatic-api"
related_terms = ["umbrella-application", "adapter-pattern", "openapi", "plug", "elixir", "phoenix-liveview"]
+++

## Definition

The OpenAPI Specification (OAS) is a standard, language-agnostic interface description for RESTful APIs. Version 3.0 defines the structure for describing endpoints, request/response schemas, authentication methods, and operational metadata in a machine-readable JSON or YAML format. It enables automatic documentation generation, client SDK generation, and interactive API explorers.

## Context in Prismatic

The Prismatic API (`prismatic_api`) auto-generates a complete OpenAPI 3.0 specification by introspecting all `Prismatic*` facade modules at boot time. Elixir `@spec` type annotations are automatically mapped to JSON Schema via `OpenApiSpex`, producing a full specification available at `/api/openapi` with an interactive Swagger UI at `/api/swaggerui`. Zero manual API documentation is required -- the specification stays in sync with the codebase automatically.

## Key Characteristics

- **Auto-Introspection**: Specification generated automatically from Elixir `@spec` annotations at boot time
- **Zero Manual Documentation**: API docs stay synchronized with code through compile-time introspection
- **Interactive Explorer**: Swagger UI at `/api/swaggerui` enables live API testing and exploration
- **Type Mapping**: Elixir typespec AST automatically converts to JSON Schema for request/response validation

## Related Terms

- [Umbrella Application](@/glossary/umbrella-application.md) - Architecture hosting the API application
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction behind API endpoints
- [EASM](@/glossary/easm.md) - Security domain exposed through the API
- [Elixir](@/glossary/elixir.md) - Language providing `@spec` annotations for auto-generation
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Web framework complementing the REST API

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
