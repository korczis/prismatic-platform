defmodule SparklineWeb.Schemas.Api.V1.AnalysisHistory do
  @moduledoc """
  OpenAPI schemas for Analysis History API endpoints.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule AnalysisHistoryItem do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AnalysisHistoryItem",
      description: "A single analysis record from history",
      type: :object,
      properties: %{
        id: %Schema{
          type: :string,
          format: :uuid,
          description: "Unique identifier of the analysis"
        },
        input_type: %Schema{
          type: :string,
          enum: ["text", "image", "url", "combined"],
          description: "Type of input that was analyzed"
        },
        input_content: %Schema{
          type: :string,
          description: "The analyzed content (truncated to 200 chars)",
          maxLength: 200
        },
        platform: %Schema{
          type: :string,
          enum: ["linkedin", "x", "instagram", "tiktok", "facebook", "unknown"],
          description: "Social media platform for optimization"
        },
        confidence_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Analysis confidence score (0.0-1.0)",
          nullable: true
        },
        result_summary: %Schema{
          type: :string,
          description: "Brief summary of analysis results",
          nullable: true
        },
        processing_time_ms: %Schema{
          type: :integer,
          description: "Time taken to process the analysis in milliseconds",
          nullable: true
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "ISO 8601 timestamp when analysis was created"
        }
      },
      required: [:id, :input_type, :created_at],
      example: %{
        "id" => "550e8400-e29b-41d4-a716-446655440000",
        "input_type" => "text",
        "input_content" =>
          "Just launched our new AI-powered content optimization platform! After 18 months of development...",
        "platform" => "linkedin",
        "confidence_score" => 0.87,
        "result_summary" => "High engagement potential with strong viral indicators",
        "processing_time_ms" => 1234,
        "created_at" => "2025-01-06T12:00:00Z"
      }
    })
  end

  defmodule AnalysisHistoryMeta do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AnalysisHistoryMeta",
      description: "Metadata for analysis history response",
      type: :object,
      properties: %{
        count: %Schema{
          type: :integer,
          description: "Number of analyses returned",
          minimum: 0
        },
        limit: %Schema{
          type: :integer,
          description: "Maximum number of results requested",
          minimum: 1,
          maximum: 100
        }
      },
      required: [:count, :limit],
      example: %{
        "count" => 10,
        "limit" => 10
      }
    })
  end

  defmodule AnalysisHistoryResponse do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AnalysisHistoryResponse",
      description: "Response containing analysis history",
      type: :object,
      properties: %{
        data: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryItem"},
          description: "List of analysis records"
        },
        meta: %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryMeta"}
      },
      required: [:data, :meta],
      example: %{
        "data" => [
          %{
            "id" => "550e8400-e29b-41d4-a716-446655440000",
            "input_type" => "text",
            "input_content" => "Just launched our new AI-powered content optimization platform!",
            "platform" => "linkedin",
            "confidence_score" => 0.87,
            "result_summary" => "High engagement potential",
            "processing_time_ms" => 1234,
            "created_at" => "2025-01-06T12:00:00Z"
          }
        ],
        "meta" => %{
          "count" => 1,
          "limit" => 10
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc false

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response",
      type: :object,
      properties: %{
        error: %Schema{
          type: :object,
          properties: %{
            code: %Schema{
              type: :string,
              description: "Error code identifier"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message"
            },
            details: %Schema{
              type: :string,
              description: "Additional error details",
              nullable: true
            }
          },
          required: [:code, :message]
        }
      },
      required: [:error],
      example: %{
        "error" => %{
          "code" => "not_found",
          "message" => "Analysis not found",
          "details" => "The requested analysis does not exist or has been deleted"
        }
      }
    })
  end
end
