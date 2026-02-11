+++
title = "API"
sort_by = "title"
template = "api/list.html"
page_template = "api/page.html"
transparent = false

[extra]
description = "Auto-introspecting REST gateway with OpenAPI 3.0 documentation"
category = "ecosystem"
icon = "terminal"
+++

The Prismatic API is an auto-introspecting REST gateway that automatically discovers all public functions across Prismatic modules and exposes them as fully documented OpenAPI 3.0 endpoints. Zero manual configuration required.

## Architecture

The API follows a scanner-registry-dispatch pattern:

1. **Scanner** -- At boot time, discovers all `Prismatic*` facade modules using Elixir introspection (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`)
2. **Registry** -- Caches discovered endpoints in ETS for fast lookup
3. **Dispatch Controller** -- Resolves `{app, action}` tuples to `module.function(args)` calls
4. **Type Mapper** -- Converts Elixir `@spec` AST to OpenAPI JSON Schema automatically

## Endpoints

### Core Routes

- `GET /api/v1/health` -- Health check and system status
- `GET /api/v1/endpoints` -- List all discovered endpoints with metadata
- `GET /api/v1/:app/:action` -- Generic dispatch for 0-2 parameter functions
- `POST /api/v1/:app/:action` -- Generic dispatch with request body parameters
- `GET /api/openapi` -- OpenAPI 3.0 JSON specification
- `GET /api/swaggerui` -- Interactive Swagger UI explorer

### Authentication

The API inherits `PrismaticWeb.Plugs.APIAuth` with role-based access control. Authentication tokens are validated against the platform's identity system.

## Connection to Lab

Lab experiments that graduate to production are automatically discovered by the API scanner. New functions added to facade modules appear as API endpoints without any additional configuration.

## Connection to Academy

The API's auto-generated OpenAPI spec serves as the definitive reference for Academy tutorials. When Academy teaches a concept, it links directly to the corresponding API endpoint documentation.

## Usage Examples

```bash
# Health check
curl http://localhost:4004/api/v1/health

# List all endpoints
curl http://localhost:4004/api/v1/endpoints

# Discover attack surface
curl -X POST http://localhost:4004/api/v1/perimeter/discover \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'
```

## Design Principles

- **Zero Configuration** -- New modules are discovered automatically
- **Type Safety** -- Elixir specs enforce request/response schemas
- **Self-Documenting** -- OpenAPI spec generated from source code
- **Safe Dispatch** -- All calls go through `safe_apply/3` with timeout protection
