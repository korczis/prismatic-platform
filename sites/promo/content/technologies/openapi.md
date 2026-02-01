+++
title = "OpenAPI/Swagger"
weight = 70
[extra]
category = "protocol"
description = "API specification standard for describing, documenting, and consuming RESTful web services"
url = "https://www.openapis.org"
version = "3.0"
icon = "openapi"
color = "green"
+++

## Overview

OpenAPI (formerly Swagger) is the API documentation standard used by the Prismatic Platform's auto-introspecting REST API. The platform generates a complete OpenAPI 3.0 specification automatically by scanning all Prismatic facade modules at boot time, mapping Elixir type specs to JSON Schema, and exposing the result through Swagger UI for interactive API exploration.

The Prismatic API's auto-introspection approach means the OpenAPI specification is always synchronized with the actual codebase -- when a module's `@spec` changes, the API documentation updates automatically. This eliminates the common problem of documentation drift and ensures that API consumers always have accurate, up-to-date documentation.

The OpenApiSpex library generates schemas, validates request parameters, and serves the interactive Swagger UI at `/api/swaggerui`, providing developers with a complete API exploration and testing interface.

## Key Features

- **Schema Definition**: JSON Schema types for request/response validation
- **Path Documentation**: Endpoint descriptions, parameters, and examples
- **Authentication**: Security scheme documentation (API keys, OAuth, JWT)
- **Code Generation**: Client SDK generation from the specification
- **Validation**: Runtime request/response validation against schema
- **Interactive UI**: Swagger UI for API exploration and testing

## Platform Integration

OpenAPI powers the platform's auto-documented REST API.

```elixir
defmodule PrismaticApi.ApiSpec do
  alias OpenApiSpex.{Info, OpenApi, Paths, Server}

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Prismatic Platform API",
        version: "1.0.0",
        description: "Auto-introspecting REST API for the Prismatic Platform"
      },
      servers: [%Server{url: "http://localhost:4004"}],
      paths: Paths.from_router(PrismaticApi.Router)
    }
    |> OpenApiSpex.resolve_schema_modules()
  end
end
```

## Configuration

```elixir
# API routes for OpenAPI
scope "/api" do
  get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  get "/swaggerui", OpenApiSpex.Plug.SwaggerUI,
    path: "/api/openapi",
    default_model_expand_depth: 3
end
```

## Related Technologies

- [GraphQL](@/technologies/graphql.md) - Alternative API paradigm
- [Phoenix Framework](@/technologies/phoenix.md) - Web framework
- [Plug](@/technologies/plug.md) - Middleware for API pipelines
- [JOSE](@/technologies/jose.md) - JWT authentication documentation

## Related Apps

- [prismatic_api](@/apps/prismatic-api.md) - OpenAPI-documented REST gateway
