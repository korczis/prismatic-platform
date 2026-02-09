+++
title = "OpenAPI Specification"
weight = 10
[extra]
description = "REST API documentation standard (v3.0) used for auto-generated API specs"
category = "architecture"
abbreviation = "OAS"
related_app = "prismatic-api"
related_terms = ["umbrella-application", "adapter-pattern", "openapi", "plug"]
+++

## Definition

The OpenAPI Specification (OAS) is a standard, language-agnostic interface description for RESTful APIs. Version 3.0 defines the structure for describing endpoints, request/response schemas, authentication methods, and operational metadata in a machine-readable JSON or YAML format. It enables automatic documentation generation, client SDK generation, and interactive API explorers.

## Context

The Prismatic API (`prismatic_api`) auto-generates a complete OpenAPI 3.0 specification by introspecting all `Prismatic*` facade modules at boot time. Elixir `@spec` type annotations are automatically mapped to JSON Schema via `OpenApiSpex`, producing a full specification available at `/api/openapi` with an interactive Swagger UI at `/api/swaggerui`. Zero manual API documentation is required.

## See Also

- [Umbrella Application](/glossary/umbrella-application/) - Architecture hosting the API app
- [Adapter Pattern](/glossary/adapter-pattern/) - Storage abstraction behind API endpoints
- [EASM](/glossary/easm/) - Domain exposed through the API
