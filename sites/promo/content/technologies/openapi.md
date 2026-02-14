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

OpenAPI (formerly Swagger) is the API documentation standard used by the Prismatic Platform's auto-introspecting [REST API](@/glossary/rest-api.md). The platform generates a complete OpenAPI 3.0 specification automatically by scanning all Prismatic facade modules at boot time, mapping [Elixir](@/glossary/elixir.md) `@spec` type annotations to JSON Schema, and exposing the result through Swagger UI for interactive API exploration.

The [Prismatic API](@/glossary/prismatic-api.md)'s auto-introspection approach means the OpenAPI specification is always synchronized with the actual codebase -- when a module's `@spec` changes, the API documentation updates automatically on the next application restart. This eliminates the common problem of documentation drift and ensures that API consumers always have accurate, up-to-date documentation without any manual authoring.

The [OpenApiSpex](https://hex.pm/packages/open_api_spex) library generates schemas, validates request parameters at runtime, and serves the interactive Swagger UI at `/api/swaggerui`, providing developers with a complete API exploration and testing interface. The [Prismatic API](@/apps/prismatic-api.md) application on port 4004 is the sole consumer of this OpenAPI infrastructure.

## Key Features

- **Auto-Introspection**: Elixir module scanning discovers all public functions and maps `@spec` AST to JSON Schema automatically
- **Schema Definition**: JSON Schema types for request/response validation, derived from Elixir typespecs
- **Path Documentation**: Endpoint descriptions, parameters, and examples generated from module docs
- **Authentication**: Security scheme documentation covering API keys, [JWT](@/technologies/jose.md), and OAuth flows
- **Runtime Validation**: Request parameters validated against the OpenAPI schema before reaching handler code
- **Interactive UI**: Swagger UI at `/api/swaggerui` for exploring and testing every endpoint interactively
- **Code Generation**: Clients can generate SDKs in any language from the exported specification

## Platform Integration

OpenAPI powers the platform's auto-documented REST API. The spec module, scanner, and type mapper work together to produce the complete specification.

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

defmodule PrismaticApi.Scanner do
  @doc "Discovers all Prismatic facade modules and their public functions"
  def scan_modules do
    :code.all_loaded()
    |> Enum.filter(fn {mod, _} -> prismatic_facade?(mod) end)
    |> Enum.flat_map(fn {mod, _} -> discover_endpoints(mod) end)
    |> Enum.map(&build_endpoint_spec/1)
  end

  defp prismatic_facade?(mod) do
    mod
    |> Atom.to_string()
    |> String.starts_with?("Elixir.Prismatic")
  end

  defp discover_endpoints(mod) do
    case Code.fetch_docs(mod) do
      {:docs_v1, _, _, _, _, _, docs} ->
        Enum.filter(docs, fn {{:function, _, _}, _, _, doc, _} -> doc != :hidden end)

      _ -> []
    end
  end
end
```

The type mapper converts Elixir [typespec](@/glossary/typespec.md) AST into OpenAPI JSON Schema definitions:

```elixir
defmodule PrismaticApi.TypeMapper do
  def elixir_to_json_schema({:type, _, :string, []}), do: %{"type" => "string"}
  def elixir_to_json_schema({:type, _, :integer, []}), do: %{"type" => "integer"}
  def elixir_to_json_schema({:type, _, :boolean, []}), do: %{"type" => "boolean"}
  def elixir_to_json_schema({:type, _, :list, [inner]}),
    do: %{"type" => "array", "items" => elixir_to_json_schema(inner)}
  def elixir_to_json_schema({:type, _, :map, fields}),
    do: %{"type" => "object", "properties" => map_fields(fields)}
end
```

## Configuration

The API routes expose the OpenAPI specification and Swagger UI alongside the generic dispatch endpoint.

```elixir
# API routes in PrismaticApi.Router
scope "/api" do
  pipe_through [:api]

  get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  get "/swaggerui", OpenApiSpex.Plug.SwaggerUI,
    path: "/api/openapi",
    default_model_expand_depth: 3

  get "/v1/health", PrismaticApi.HealthController, :index
  get "/v1/endpoints", PrismaticApi.EndpointController, :index
  match :*, "/v1/:app/:action", PrismaticApi.DispatchController, :dispatch
end
```

## Best Practices

- **Let introspection generate the spec** -- never write OpenAPI YAML manually; the scanner ensures accuracy
- **Add `@doc` and `@spec` to all facade functions** -- these are the source material for API documentation
- **Use OpenApiSpex cast and validate plugs** -- validate incoming requests against the schema before handler code executes
- **Version the API path** -- `/api/v1/` prefix allows future breaking changes without disrupting existing clients
- **Test the spec** -- verify that the generated OpenAPI JSON is valid using `OpenApiSpex.TestAssertions`

## Related Technologies

- [GraphQL](@/technologies/graphql.md) - Alternative API paradigm via [Absinthe](@/technologies/absinthe.md)
- [Phoenix Framework](@/technologies/phoenix.md) - Web framework hosting the API
- [Plug](@/technologies/plug.md) - Middleware pipeline for request validation
- [JOSE](@/technologies/jose.md) - JWT authentication documented in the security schemes

## Related Apps

- [prismatic_api](@/apps/prismatic-api.md) - The auto-introspecting REST [API gateway](@/glossary/api-gateway.md) on port 4004
- [prismatic_web](@/apps/prismatic-web.md) - The main web application whose facades are exposed through the API
