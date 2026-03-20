# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Schemas.SecurityRatingApi do
  @moduledoc """
  OpenAPI schemas for Security Rating API endpoints
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule SecurityRatingRequest do
    @moduledoc "Request schema for security rating assessment"

    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "SecurityRatingRequest",
      description: "Request to assess security rating for a domain",
      type: :object,
      properties: %{
        domain: %Schema{
          type: :string,
          description: "Domain to assess (e.g., example.com)",
          # Regex patterns are not supported in JSON Schema - use string format
          format: :hostname
        },
        include_history: %Schema{
          type: :boolean,
          description: "Include historical rating data",
          default: false
        }
      },
      required: [:domain],
      example: %{
        "domain" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "include_history" => true
      }
    })
  end

  defmodule SecurityRating do
    @moduledoc "Security rating details"

    OpenApiSpex.schema(%{
      title: "SecurityRating",
      description: "Security rating for a domain",
      type: :object,
      properties: %{
        grade: %Schema{
          type: :string,
          description: "Letter grade (A, B, C, D, F)",
          enum: ["A", "B", "C", "D", "F"]
        },
        score: %Schema{
          type: :integer,
          description: "Numeric score (300-900)",
          minimum: 300,
          maximum: 900
        },
        industry_percentile: %Schema{
          type: :integer,
          description: "Percentile ranking within industry",
          minimum: 0,
          maximum: 100
        },
        confidence: %Schema{
          type: :number,
          description: "Confidence level (0.0-1.0)",
          minimum: 0.0,
          maximum: 1.0
        },
        factors: %Schema{
          type: :object,
          description: "Individual rating factors",
          properties: %{
            network_security: %Schema{type: :integer, minimum: 0, maximum: 100},
            application_security: %Schema{type: :integer, minimum: 0, maximum: 100},
            endpoint_security: %Schema{type: :integer, minimum: 0, maximum: 100},
            patching_cadence: %Schema{type: :integer, minimum: 0, maximum: 100}
          }
        },
        assessed_at: %Schema{type: :string, format: :datetime, description: "Assessment timestamp"}
      },
      required: [:grade, :score, :confidence, :assessed_at],
      example: %{
        "grade" => "B",
        "score" => 780,
        "industry_percentile" => 72,
        "confidence" => 0.95,
        "factors" => %{
          "network_security" => 85,
          "application_security" => 78,
          "endpoint_security" => 90,
          "patching_cadence" => 70
        },
        "assessed_at" => "2026-01-30T10:30:00Z"
      }
    })
  end

  defmodule RatingTrend do
    @moduledoc "Historical rating trend data"

    OpenApiSpex.schema(%{
      title: "RatingTrend",
      description: "Historical rating changes",
      type: :object,
      properties: %{
        date: %Schema{type: :string, format: :date, description: "Date of rating"},
        grade: %Schema{type: :string, enum: ["A", "B", "C", "D", "F"]},
        score: %Schema{type: :integer, minimum: 300, maximum: 900}
      },
      required: [:date, :grade, :score],
      example: %{
        "date" => "2026-01-15",
        "grade" => "B",
        "score" => 770
      }
    })
  end

  defmodule SecurityRatingResponse do
    @moduledoc "Response schema for security rating"

    OpenApiSpex.schema(%{
      title: "SecurityRatingResponse",
      description: "Security rating assessment response",
      type: :object,
      properties: %{
        domain: %Schema{type: :string, description: "Assessed domain"},
        rating: %OpenApiSpex.Reference{"$ref": "#/components/schemas/SecurityRating"},
        history: %Schema{
          type: :array,
          description: "Historical ratings (if requested)",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/RatingTrend"},
          nullable: true
        }
      },
      required: [:domain, :rating],
      example: %{
        "domain" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "rating" => %{
          "grade" => "B",
          "score" => 780,
          "industry_percentile" => 72,
          "confidence" => 0.95,
          "assessed_at" => "2026-01-30T10:30:00Z"
        },
        "history" => [
          %{"date" => "2026-01-15", "grade" => "B", "score" => 770},
          %{"date" => "2026-01-01", "grade" => "C", "score" => 750}
        ]
      }
    })
  end
end
