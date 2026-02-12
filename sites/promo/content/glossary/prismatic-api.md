+++
title = "Prismatic API"
weight = 45
[extra]
category = "technology"
description = "Auto-introspecting REST gateway exposing all facade modules via OpenAPI 3.0"
related_terms = ["rest-api", "openapi", "phoenix", "graphql", "jwt", "rbac"]
+++

## Definition

Prismatic API (`prismatic_api`) is a standalone Phoenix application that automatically discovers all public functions across Prismatic facade modules and exposes them as a fully documented OpenAPI 3.0 REST API on port 4004. Using Elixir introspection (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`), the scanner builds an ETS-cached endpoint registry at boot time with zero manual configuration. A generic dispatch controller resolves `{app, action}` tuples to `module.function(args)` calls, with automatic type mapping from Elixir `@spec` AST to OpenAPI JSON Schema.

## Context in Prismatic

Within the Prismatic Platform's 89-app umbrella, prismatic_api provides universal programmatic access to all platform capabilities. The auto-discovery scanner finds facade modules at startup, mapping their public functions to REST endpoints. SwaggerUI at `/api/swaggerui` provides interactive API documentation. The dispatch controller at `/api/v1/:app/:action` routes requests using GET for 0-2 parameter functions and POST for others. Authentication inherits from `PrismaticWeb.Plugs.APIAuth` with RBAC enforcement, ensuring all API access follows the platform's security model.

## Key Characteristics

- **Auto-Discovery**: Boot-time introspection of all Prismatic facade modules with zero manual registration
- **OpenAPI 3.0**: Full specification with SwaggerUI, generated from Elixir typespecs automatically
- **Generic Dispatch**: Single controller resolves any facade function call via `safe_apply/3`
- **Type Mapping**: Elixir `@spec` AST nodes automatically convert to OpenAPI JSON Schema definitions

## Related Terms

- [REST API](@/glossary/rest-api.md) - Architectural style that Prismatic API implements
- [OpenAPI](@/glossary/openapi.md) - Specification standard for API documentation and schema
- [Phoenix](@/glossary/phoenix.md) - Web framework powering the API application
- [JWT](@/glossary/jwt.md) - Token format used for API authentication
- [RBAC](@/glossary/rbac.md) - Role-based access control enforced on all API endpoints

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
