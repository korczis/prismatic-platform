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

## Definition & Overview

The OpenAPI Specification (OAS), formerly known as the Swagger Specification, is a standard, language-agnostic interface description format for RESTful APIs. Version 3.0, the current major release, defines a comprehensive structure for describing API endpoints, request and response schemas, authentication methods, server configurations, and operational metadata in machine-readable JSON or YAML format. The specification is maintained by the OpenAPI Initiative under the Linux Foundation and has become the industry standard for API documentation.

OpenAPI serves three primary purposes in modern software engineering. First, it provides **human-readable documentation** through tools like Swagger UI and Redoc that render interactive API explorers from the specification. Second, it enables **automated code generation** of client SDKs, server stubs, and test harnesses across dozens of programming languages through tools like OpenAPI Generator. Third, it serves as a **contract** between API producers and consumers, enabling independent development and validation of both sides against the same specification.

The specification describes every aspect of an API: available endpoints (paths), HTTP methods supported by each endpoint, request parameters (path, query, header, cookie), request body schemas, response schemas for each status code, authentication schemes, server URLs, and metadata like API version, contact information, and license. This comprehensive description enables tooling to validate requests and responses at runtime, generate test cases, and produce accurate documentation automatically.

For platforms that expose programmatic interfaces, OpenAPI is not merely a documentation format -- it is an architectural component that ensures API contracts are explicit, versioned, and machine-verifiable. When combined with auto-introspection capabilities, OpenAPI eliminates the common problem of documentation drift, where the specification diverges from the actual implementation over time.

## Technical Deep Dive

### OpenAPI 3.0 Document Structure

An OpenAPI 3.0 document follows a hierarchical structure:

| Component | Purpose | Example |
|-----------|---------|---------|
| **openapi** | Specification version | `"3.0.3"` |
| **info** | API metadata (title, version, description) | `{title: "Prismatic API", version: "1.0.0"}` |
| **servers** | Base URLs for API deployment | `[{url: "https://api.prismatic.dev"}]` |
| **paths** | Available endpoints and operations | `{"/api/v1/perimeter/discover": {post: ...}}` |
| **components** | Reusable schemas, parameters, responses | `{schemas: {SecurityRating: ...}}` |
| **security** | Global authentication requirements | `[{bearerAuth: []}]` |
| **tags** | Grouping mechanism for operations | `[{name: "Perimeter", description: "EASM"}]` |

### Type System Mapping

The critical challenge in auto-generating OpenAPI specifications from Elixir code is mapping Elixir's type system to JSON Schema. The type mapping must handle Elixir's rich typespec vocabulary:

| Elixir Type | JSON Schema | Notes |
|-------------|-------------|-------|
| `integer()` | `{type: "integer"}` | Direct mapping |
| `float()` | `{type: "number", format: "float"}` | IEEE 754 |
| `String.t()` | `{type: "string"}` | Direct mapping |
| `boolean()` | `{type: "boolean"}` | Direct mapping |
| `atom()` | `{type: "string"}` | Serialized as string |
| `list(t)` | `{type: "array", items: ...}` | Recursive mapping |
| `map()` | `{type: "object"}` | Generic object |
| `%{key: value}` | `{type: "object", properties: ...}` | Typed properties |
| `t() \| nil` | `{oneOf: [type_schema, {type: "null"}]}` | Nullable |
| `{:ok, t()} \| {:error, t()}` | Response schema with status codes | Result tuple mapping |

### OpenApiSpex Integration

```elixir
defmodule PrismaticApi.Schemas.SecurityRating do
  @moduledoc """
  OpenAPI schema for security rating responses.
  Auto-generated from Elixir typespec annotations.
  """

  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "SecurityRating",
    description: "Security rating assessment for a domain",
    type: :object,
    required: [:grade, :score, :domain],
    properties: %{
      domain: %OpenApiSpex.Schema{
        type: :string,
        description: "Assessed domain name",
        example: "example.com"
      },
      grade: %OpenApiSpex.Schema{
        type: :string,
        enum: ["A", "B", "C", "D", "F"],
        description: "Letter grade (A-F)"
      },
      score: %OpenApiSpex.Schema{
        type: :integer,
        minimum: 300,
        maximum: 900,
        description: "Numeric score (300-900)"
      },
      industry_percentile: %OpenApiSpex.Schema{
        type: :number,
        format: :float,
        minimum: 0.0,
        maximum: 100.0,
        description: "Industry percentile ranking"
      },
      assessed_at: %OpenApiSpex.Schema{
        type: :string,
        format: :"date-time",
        description: "ISO 8601 assessment timestamp"
      }
    }
  })
end
```

## Architecture & Implementation

### Auto-Introspection Pipeline

The Prismatic API's auto-introspection pipeline eliminates manual API documentation entirely by generating the OpenAPI specification from Elixir source code at boot time:

```
Boot Time                        Runtime                    Client
+-----------------+         +------------------+       +-------------+
| Module Scanner  |         | Dispatch         |       | Swagger UI  |
| - Code.fetch_   |-------->| Controller       |       | - /api/     |
|   docs/1        |    |    | - {app, action}  |       |   swaggerui |
| - Typespec.     |    |    |   resolution     |<------|             |
|   fetch_specs/1 |    |    | - safe_apply/3   |       | API Client  |
| - __info__/1    |    |    +------------------+       | - SDK gen   |
+---------+-------+    |                               +-------------+
          |            v
          |    +------------------+
          +--->| ETS Registry     |
          |    | - endpoint cache |
          |    | - O(1) lookup    |
          |    +------------------+
          |
          v
+-----------------+
| TypeMapper      |
| - @spec -> JSON |
|   Schema        |
| - Recursive     |
|   type walking  |
+--------+--------+
         |
         v
+-----------------+
| ApiSpec Module  |
| - OpenAPI 3.0   |
| - /api/openapi  |
+-----------------+
```

### Scanner Implementation

```elixir
defmodule PrismaticApi.Scanner do
  @moduledoc """
  Auto-discovers all Prismatic facade modules and registers
  their public functions as API endpoints.
  """

  @prismatic_prefix "Prismatic"

  @spec scan_and_register() :: {:ok, non_neg_integer()}
  def scan_and_register do
    endpoints =
      :code.all_loaded()
      |> Enum.map(fn {module, _} -> module end)
      |> Enum.filter(&prismatic_facade?/1)
      |> Enum.flat_map(&extract_endpoints/1)
      |> Enum.each(&register_endpoint/1)

    {:ok, length(endpoints)}
  end

  defp prismatic_facade?(module) do
    module_name = Atom.to_string(module)

    String.starts_with?(module_name, "Elixir.#{@prismatic_prefix}") and
      not String.contains?(module_name, ".Impl.") and
      not String.contains?(module_name, ".Internal.")
  end

  defp extract_endpoints(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, :elixir, _, module_doc, _, function_docs} ->
        function_docs
        |> Enum.filter(fn {{kind, _name, _arity}, _, _, doc, _} ->
          kind == :function and doc != :hidden
        end)
        |> Enum.map(fn {{:function, name, arity}, _, _, doc, _} ->
          specs = fetch_specs(module, name, arity)
          %{module: module, function: name, arity: arity, doc: doc, specs: specs}
        end)

      _ ->
        []
    end
  end
end
```

## Usage in Prismatic Platform

The [Prismatic API](@/glossary/prismatic-api.md) (`prismatic_api`) auto-generates a complete OpenAPI 3.0 specification by introspecting all `Prismatic*` facade modules at boot time. Using Elixir introspection (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`), the scanner builds an ETS-cached endpoint registry with zero manual configuration.

### Available Endpoints

| Route | Method | Description |
|-------|--------|-------------|
| `/api/v1/health` | GET | Health check endpoint |
| `/api/v1/endpoints` | GET | List all discovered endpoints |
| `/api/v1/:app/:action` | GET/POST | Generic dispatch (GET for 0-2 params, POST otherwise) |
| `/api/openapi` | GET | OpenAPI 3.0 JSON specification |
| `/api/swaggerui` | GET | Interactive Swagger UI documentation |

### Type Mapping Flow

Elixir `@spec` type annotations are automatically mapped to JSON Schema via `OpenApiSpex`. The type mapper walks the AST representation of Elixir typespecs, recursively converting each type node to its JSON Schema equivalent. This produces a specification that stays in sync with the codebase automatically -- when a function signature changes, the API documentation updates on the next deployment.

### Runtime Validation

OpenApiSpex provides runtime request validation against the generated schemas. Every incoming API request is validated against the specification before reaching the dispatch controller, ensuring that malformed requests produce clear 422 Unprocessable Entity responses with detailed error messages.

## Code Examples

### Generic Dispatch Controller

```elixir
defmodule PrismaticApi.DispatchController do
  @moduledoc """
  Generic dispatch controller that resolves {app, action} tuples
  to module.function(args) calls using the ETS endpoint registry.
  """

  use PrismaticApi, :controller

  @spec dispatch(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dispatch(conn, %{"app" => app, "action" => action} = params) do
    with {:ok, endpoint} <- lookup_endpoint(app, action),
         {:ok, args} <- extract_args(params, endpoint),
         {:ok, result} <- safe_apply(endpoint.module, endpoint.function, args) do
      conn
      |> put_status(200)
      |> json(%{data: result, meta: %{app: app, action: action}})
    else
      {:error, :not_found} ->
        conn |> put_status(404) |> json(%{error: "Endpoint not found"})

      {:error, :invalid_args, details} ->
        conn |> put_status(422) |> json(%{error: "Invalid arguments", details: details})

      {:error, reason} ->
        conn |> put_status(500) |> json(%{error: "Internal error", reason: inspect(reason)})
    end
  end

  defp safe_apply(module, function, args) do
    try do
      result = apply(module, function, args)
      {:ok, result}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end
end
```

### API Specification Module

```elixir
defmodule PrismaticApi.ApiSpec do
  @moduledoc """
  OpenAPI 3.0 specification for the Prismatic API.
  Generated from introspected module typespecs.
  """

  @behaviour OpenApiSpex.OpenApi

  @impl true
  def spec do
    %OpenApiSpex.OpenApi{
      info: %OpenApiSpex.Info{
        title: "Prismatic Platform API",
        version: "1.0.0",
        description: "Auto-introspecting REST API for the Prismatic Platform"
      },
      servers: [
        %OpenApiSpex.Server{url: "http://localhost:4004", description: "Development"},
        %OpenApiSpex.Server{url: "https://prismatic-prod.fly.dev", description: "Production"}
      ],
      paths: generate_paths(),
      components: generate_components()
    }
    |> OpenApiSpex.resolve_schema_modules()
  end
end
```

## Best Practices

1. **Keep Typespecs Accurate**: Since the OpenAPI specification is generated from `@spec` annotations, inaccurate typespecs produce inaccurate API documentation. Maintain typespecs as part of the implementation, not as an afterthought.

2. **Document with @doc**: The `@doc` attribute provides the description field in the OpenAPI operation. Write clear, concise documentation that serves both Elixir developers reading the source and API consumers reading the Swagger UI.

3. **Use Structured Return Types**: Define custom types for return values rather than using bare `map()`. Custom types map to named schemas in OpenAPI, producing more informative documentation.

4. **Version the API**: Include version information in the URL path (`/api/v1/`) and in the OpenAPI info object. This enables backward-compatible evolution of the API.

5. **Validate at Runtime**: Enable OpenApiSpex request validation in production to catch malformed requests before they reach business logic. This provides clear error messages and prevents unexpected behavior.

## Common Pitfalls

- **Documentation Drift**: If manual modifications are made to the generated specification, they will be overwritten on the next boot. All customizations should be made through the source code (typespecs, docs, schema modules).

- **Complex Type Mapping**: Some Elixir types (opaque types, complex union types, recursive types) may not map cleanly to JSON Schema. Test the generated specification with Swagger UI to verify correct rendering.

- **Missing Specs**: Functions without `@spec` annotations cannot be type-mapped. The scanner includes them as endpoints but without request/response schemas, reducing the documentation's usefulness.

- **Performance at Scale**: Introspecting hundreds of modules at boot time adds startup latency. The ETS cache ensures this cost is paid only once, but initial boot time should be monitored.

- **Security Schema Gaps**: Auto-generated specifications may not capture all authentication requirements. Verify that security schemes (Bearer tokens, API keys) are correctly represented in the generated specification.

## Related Concepts

- [Prismatic API](@/glossary/prismatic-api.md) - The application that auto-generates OpenAPI specifications
- [Umbrella Application](@/glossary/umbrella-application.md) - Architecture hosting the API application
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction behind API endpoints
- [Elixir](@/glossary/elixir.md) - Language providing `@spec` annotations for auto-generation
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Web framework complementing the REST API
- [RBAC](@/glossary/rbac.md) - Role-based access control enforced on API endpoints
- [Plug](@/glossary/plug.md) - Request pipeline handling API middleware

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
- [Prismatic API App](@/apps/prismatic-api.md) - API application documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)