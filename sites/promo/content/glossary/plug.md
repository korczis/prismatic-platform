+++
title = "Plug"
weight = 15
[extra]
category = "architecture"
description = "Composable module specification for building request processing pipelines in Phoenix web applications."
related_terms = ["phoenix", "openapi", "rbac", "endpoint", "openapi-spec"]
+++

## Definition

Plug is a specification and library for composable modules that process web requests in the Elixir ecosystem. Every Plug receives a connection struct (`%Plug.Conn{}`), transforms it, and passes it forward. Plugs compose into pipelines, enabling middleware-style request processing for authentication, logging, parsing, and response formatting.

There are two types: function plugs (simple functions) and module plugs (modules implementing `init/1` and `call/2` callbacks).

## Context in Prismatic

The Prismatic Platform uses Plug extensively across its Phoenix applications. The API gateway (`prismatic_api`) chains plugs for authentication (`APIAuth`), RBAC authorization, request validation, and OpenAPI spec enforcement. The web dashboard (`prismatic_web`) uses plug pipelines for session management and LiveView setup. Custom plugs enforce platform-specific concerns like rate limiting and telemetry instrumentation.

## Key Characteristics

- **Composability**: Plugs chain together into sequential processing pipelines
- **Connection-Centric**: All plugs operate on the `%Plug.Conn{}` struct
- **Two Forms**: Function plugs for simple transforms, module plugs for stateful processing
- **Phoenix Integration**: Phoenix router pipelines are sequences of plugs

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Web framework built on Plug
- [OpenAPI](@/glossary/openapi.md) - API specification enforced through plugs
- [RBAC](@/glossary/rbac.md) - Access control implemented via plugs

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
