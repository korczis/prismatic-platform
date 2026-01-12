defmodule SparklineWeb.Schemas.Common do
  @moduledoc """
  Common OpenAPI schemas shared across multiple endpoints.

  Provides reusable schemas for consistent error handling and response structures
  throughout the API.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule ErrorResponse do
    @moduledoc """
    Global error response schema for generic API errors.

    Used as a fallback for endpoints that don't have domain-specific error schemas.
    Provides a consistent error structure across all API endpoints.
    """

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Generic error response for API failures",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:code, :message],
          properties: %{
            code: %Schema{
              type: :string,
              description: "Machine-readable error code",
              example: "not_found"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              example: "Resource not found"
            },
            details: %Schema{
              type: :string,
              description: "Additional details about the error",
              nullable: true,
              example:
                "The requested resource could not be found or you don't have permission to access it"
            }
          }
        }
      },
      example: %{
        "error" => %{
          "code" => "not_found",
          "message" => "Resource not found",
          "details" =>
            "The requested resource could not be found or you don't have permission to access it"
        }
      }
    })
  end
end
