defmodule AppAiDriftWeb.Schemas.Common do
  @moduledoc """
  Common OpenAPI schemas shared across all AI Drift API endpoints
  """

  alias OpenApiSpex.Schema

  defmodule ErrorResponse do
    @moduledoc "Error response schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response format",
      type: :object,
      properties: %{
        error: %Schema{
          type: :object,
          properties: %{
            code: %Schema{type: :string, description: "Error code"},
            message: %Schema{type: :string, description: "Human-readable error message"},
            details: %Schema{
              type: :object,
              description: "Additional error details",
              additionalProperties: true
            }
          },
          required: [:code, :message]
        }
      },
      required: [:error],
      example: %{
        error: %{
          code: "invalid_event",
          message: "Event validation failed",
          details: %{field: "confidence", reason: "must be between 0.0 and 1.0"}
        }
      }
    })
  end

  defmodule PaginationMeta do
    @moduledoc "Pagination metadata schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "PaginationMeta",
      description: "Pagination metadata",
      type: :object,
      properties: %{
        total: %Schema{type: :integer, description: "Total number of items"},
        page: %Schema{type: :integer, description: "Current page number"},
        per_page: %Schema{type: :integer, description: "Items per page"},
        total_pages: %Schema{type: :integer, description: "Total number of pages"}
      },
      required: [:total, :page, :per_page, :total_pages],
      example: %{
        total: 1250,
        page: 1,
        per_page: 50,
        total_pages: 25
      }
    })
  end
end
