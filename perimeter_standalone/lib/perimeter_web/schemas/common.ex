defmodule PrismaticPerimeterWeb.Schemas.Common do
  @moduledoc """
  Common schemas shared across all API endpoints
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule ErrorResponse do
    @moduledoc "Standard error response schema"

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Standard error response",
      type: :object,
      properties: %{
        error: %Schema{
          type: :object,
          properties: %{
            message: %Schema{type: :string, description: "Error message"},
            code: %Schema{type: :string, description: "Error code"},
            details: %Schema{type: :object, description: "Additional error details", nullable: true}
          },
          required: [:message]
        }
      },
      required: [:error],
      example: %{
        "error" => %{
          "message" => "Invalid domain format",
          "code" => "invalid_input",
          "details" => %{"field" => "domain"}
        }
      }
    })
  end

  defmodule PaginationMeta do
    @moduledoc "Pagination metadata schema"

    OpenApiSpex.schema(%{
      title: "PaginationMeta",
      description: "Pagination information",
      type: :object,
      properties: %{
        total: %Schema{type: :integer, description: "Total number of items"},
        page: %Schema{type: :integer, description: "Current page number"},
        per_page: %Schema{type: :integer, description: "Items per page"},
        total_pages: %Schema{type: :integer, description: "Total number of pages"}
      },
      required: [:total, :page, :per_page, :total_pages],
      example: %{
        "total" => 150,
        "page" => 1,
        "per_page" => 20,
        "total_pages" => 8
      }
    })
  end

  defmodule HealthResponse do
    @moduledoc "Health check response schema"

    OpenApiSpex.schema(%{
      title: "HealthResponse",
      description: "Service health status",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          description: "Service status",
          enum: ["healthy", "degraded"]
        },
        service: %Schema{type: :string, description: "Service name"},
        database: %Schema{
          type: :string,
          description: "Database status",
          enum: ["connected", "unavailable"]
        },
        timestamp: %Schema{type: :string, format: "date-time", description: "Check timestamp"},
        error: %Schema{type: :string, description: "Error message if degraded", nullable: true}
      },
      required: [:status, :service, :database, :timestamp],
      example: %{
        "status" => "healthy",
        "service" => "prismatic_perimeter",
        "database" => "connected",
        "timestamp" => "2026-02-04T12:00:00Z"
      }
    })
  end
end
