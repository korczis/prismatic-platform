defmodule PrismaticApi.Spec.ApiSpec do
  @moduledoc """
  Auto-generated OpenAPI 3.0 specification from discovered endpoints.

  Implements `OpenApiSpex.OpenApi` behaviour and dynamically builds
  the spec from the Discovery Registry at request time.

  ## Features

  - **Auto-Discovery**: Scans all Prismatic facade modules at boot
  - **Type-Safe Schemas**: Converts @spec types to JSON Schema
  - **Full Documentation**: Extracts @doc for summaries and descriptions
  - **Smart HTTP Methods**: GET for simple queries, POST for complex ops
  - **Security Schemes**: BearerAuth and SessionAuth definitions
  - **Interactive Docs**: Serves SwaggerUI at /api/swaggerui

  ## Architecture

  ```
  Discovery.Registry.all_endpoints()
    |> OperationBuilder.build_operation/1
    |> SchemaBuilder.build_responses/1
    |> TagBuilder.build_tags/1
    => %OpenApiSpex.OpenApi{}
  ```
  """

  @behaviour OpenApiSpex.OpenApi

  alias OpenApiSpex.Components
  alias OpenApiSpex.Contact
  alias OpenApiSpex.ExternalDocumentation
  alias OpenApiSpex.Info
  alias OpenApiSpex.License
  alias OpenApiSpex.OpenApi
  alias OpenApiSpex.PathItem
  alias OpenApiSpex.SecurityScheme
  alias OpenApiSpex.Server
  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.Spec.McpPaths
  alias PrismaticApi.Spec.OperationBuilder
  alias PrismaticApi.Spec.TagBuilder

  @version "1.0.0"

  @impl OpenApiSpex.OpenApi
  @spec spec() :: OpenApi.t()
  def spec do
    endpoints = Registry.all_endpoints()
    module_count = endpoints |> Enum.map(& &1.module) |> Enum.uniq() |> length()

    %OpenApi{
      openapi: "3.0.3",
      info: build_info(endpoints, module_count),
      servers: build_servers(),
      paths: build_paths(endpoints),
      tags: TagBuilder.build_tags(endpoints),
      components: build_components(),
      security: default_security(),
      externalDocs: external_docs()
    }
  end

  @doc """
  Returns the API version.
  """
  @spec version() :: String.t()
  def version, do: @version

  # Private functions

  defp build_info(endpoints, module_count) do
    %Info{
      title: "Prismatic Platform API",
      version: @version,
      description: """
      # Auto-Generated REST API for the Prismatic Platform

      This API is automatically generated from Elixir module introspection.
      Every public function with `@spec` and `@doc` in Prismatic facade modules
      is exposed as a REST endpoint.

      ## Statistics

      - **#{length(endpoints)}** endpoints auto-discovered
      - **#{module_count}** facade modules scanned
      - Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}

      ## URL Pattern

      ```
      GET/POST /api/v1/:app/:action
      ```

      Where:
      - `:app` is the snake_case application name (e.g., `storage`, `perimeter`)
      - `:action` is the function name (e.g., `get`, `discover`)

      ## HTTP Method Selection

      | Condition | Method |
      |-----------|--------|
      | 0-2 simple parameters | GET |
      | 3+ parameters or complex types | POST |
      | Function name starts with `create_`, `update_`, `delete_` | POST/PUT/DELETE |

      ## Authentication

      All endpoints (except health checks) require authentication via:
      - **BearerAuth**: API token in `Authorization: Bearer prism_xxx` header
      - **SessionAuth**: Session cookie from web login

      ## Response Format

      All responses follow a consistent envelope:

      ```json
      {
        "ok": true,
        "data": { ... }
      }
      ```

      Or for errors:

      ```json
      {
        "ok": false,
        "error": "Error message",
        "code": "ERROR_CODE",
        "details": { ... }
      }
      ```

      ## Rate Limiting

      - Default: 100 requests/minute per API key
      - Batch operations: 20 requests/minute
      - Search operations: 50 requests/minute
      """,
      contact: %Contact{
        name: "Prismatic Platform Team",
        url: "https://github.com/prismatic-platform/prismatic-platform",
        email: "support@prismatic-platform.io"
      },
      license: %License{
        name: "Proprietary",
        url: "https://prismatic-platform.io/license"
      },
      termsOfService: "https://prismatic-platform.io/terms"
    }
  end

  defp build_servers do
    [
      %Server{
        url: "http://localhost:4004",
        description: "Development server (local)"
      },
      %Server{
        url: "https://api.prismatic-staging.fly.dev",
        description: "Staging server"
      },
      %Server{
        url: "https://api.prismatic-prod.fly.dev",
        description: "Production server"
      }
    ]
  end

  defp build_paths(endpoints) do
    discovered =
      for endpoint <- endpoints, into: %{} do
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        operation = OperationBuilder.build_operation(endpoint)

        path_item =
          case endpoint.http_method do
            :get -> %PathItem{get: operation}
            :post -> %PathItem{post: operation}
            :put -> %PathItem{put: operation}
            :delete -> %PathItem{delete: operation}
            :patch -> %PathItem{patch: operation}
          end

        {path, path_item}
      end

    # Merge explicit MCP HTTP routes alongside discovered facade endpoints.
    Map.merge(discovered, McpPaths.paths())
  end

  defp build_components do
    %Components{
      securitySchemes: %{
        "BearerAuth" => %SecurityScheme{
          type: "http",
          scheme: "bearer",
          bearerFormat: "prism_xxx",
          description: """
          API token authentication.

          Obtain a token from the web interface or via the `/api/v1/auth/token` endpoint.

          Format: `prism_` followed by 32 random characters.

          Example: `Authorization: Bearer ***REMOVED***...`
          """
        },
        "SessionAuth" => %SecurityScheme{
          type: "apiKey",
          in: "cookie",
          name: "_prismatic_key",
          description: """
          Session cookie authentication.

          Automatically set when logging in via the web interface.
          Used primarily for Swagger UI interactive testing.
          """
        }
      },
      schemas: build_common_schemas()
    }
  end

  defp build_common_schemas do
    %{
      "SuccessResponse" => %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          "ok" => %OpenApiSpex.Schema{type: :boolean, enum: [true]},
          "data" => %OpenApiSpex.Schema{type: :object, additionalProperties: true}
        },
        required: ["ok"]
      },
      "ErrorResponse" => %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          "ok" => %OpenApiSpex.Schema{type: :boolean, enum: [false]},
          "error" => %OpenApiSpex.Schema{type: :string},
          "code" => %OpenApiSpex.Schema{type: :string},
          "details" => %OpenApiSpex.Schema{type: :object, additionalProperties: true}
        },
        required: ["ok", "error"]
      },
      "PaginatedResponse" => %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          "ok" => %OpenApiSpex.Schema{type: :boolean},
          "data" => %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :object}},
          "pagination" => %OpenApiSpex.Schema{
            type: :object,
            properties: %{
              "page" => %OpenApiSpex.Schema{type: :integer},
              "page_size" => %OpenApiSpex.Schema{type: :integer},
              "total_count" => %OpenApiSpex.Schema{type: :integer},
              "total_pages" => %OpenApiSpex.Schema{type: :integer}
            }
          }
        }
      },
      "HealthResponse" => %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          "ok" => %OpenApiSpex.Schema{type: :boolean},
          "status" => %OpenApiSpex.Schema{
            type: :string,
            enum: ["healthy", "degraded", "unhealthy"]
          },
          "timestamp" => %OpenApiSpex.Schema{type: :string, format: "date-time"},
          "version" => %OpenApiSpex.Schema{type: :string},
          "endpoints" => %OpenApiSpex.Schema{type: :integer}
        }
      }
    }
    |> Map.merge(McpPaths.schemas())
  end

  defp default_security do
    [
      %{"BearerAuth" => []},
      %{"SessionAuth" => []}
    ]
  end

  defp external_docs do
    %ExternalDocumentation{
      description: "Prismatic Platform Documentation",
      url: "https://github.com/prismatic-platform/prismatic-platform/blob/main/CLAUDE.md"
    }
  end
end
