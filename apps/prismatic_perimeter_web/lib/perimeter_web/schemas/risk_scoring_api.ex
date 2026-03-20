# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Schemas.RiskScoringApi do
  @moduledoc """
  OpenAPI schemas for Risk Scoring API endpoints
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule RiskScoreRequest do
    @moduledoc "Request schema for risk score calculation"

    OpenApiSpex.schema(%{
      title: "RiskScoreRequest",
      description: "Request to calculate risk score",
      type: :object,
      properties: %{
        target: %Schema{type: :string, description: "Target to assess"},
        include_factors: %Schema{
          type: :boolean,
          description: "Include detailed risk factors",
          default: true
        }
      },
      required: [:target],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "include_factors" => true
      }
    })
  end

  defmodule RiskFactor do
    @moduledoc "Individual risk factor"

    OpenApiSpex.schema(%{
      title: "RiskFactor",
      description: "Risk factor details",
      type: :object,
      properties: %{
        category: %Schema{type: :string, description: "Risk category"},
        score: %Schema{type: :integer, minimum: 0, maximum: 100},
        severity: %Schema{
          type: :string,
          enum: ["critical", "high", "medium", "low", "info"]
        },
        confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
        evidence: %Schema{type: :array, items: %Schema{type: :string}},
        impact: %Schema{type: :string, description: "Business impact description"}
      },
      required: [:category, :score, :severity, :confidence],
      example: %{
        "category" => "Exposed Vulnerabilities",
        "score" => 85,
        "severity" => "high",
        "confidence" => 0.92,
        "evidence" => ["CVE-2023-1234 detected on port 443", "Outdated SSL/TLS configuration"],
        "impact" => "High risk of data breach through known vulnerabilities"
      }
    })
  end

  defmodule RiskScore do
    @moduledoc "Overall risk score"

    OpenApiSpex.schema(%{
      title: "RiskScore",
      description: "Comprehensive risk assessment",
      type: :object,
      properties: %{
        overall_score: %Schema{type: :integer, minimum: 0, maximum: 100},
        risk_level: %Schema{
          type: :string,
          enum: ["critical", "high", "medium", "low", "minimal"]
        },
        confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
        factors: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/RiskFactor"}
        },
        trend: %Schema{
          type: :string,
          description: "Risk trend over time",
          enum: ["increasing", "stable", "decreasing"]
        },
        assessed_at: %Schema{type: :string, format: :datetime}
      },
      required: [:overall_score, :risk_level, :confidence, :assessed_at],
      example: %{
        "overall_score" => 68,
        "risk_level" => "medium",
        "confidence" => 0.89,
        "factors" => [
          %{
            "category" => "Exposed Vulnerabilities",
            "score" => 85,
            "severity" => "high",
            "confidence" => 0.92
          }
        ],
        "trend" => "decreasing",
        "assessed_at" => "2026-01-30T10:30:00Z"
      }
    })
  end

  defmodule RiskScoreResponse do
    @moduledoc "Response schema for risk score"

    OpenApiSpex.schema(%{
      title: "RiskScoreResponse",
      description: "Risk score assessment response",
      type: :object,
      properties: %{
        target: %Schema{type: :string},
        risk_score: %OpenApiSpex.Reference{"$ref": "#/components/schemas/RiskScore"}
      },
      required: [:target, :risk_score],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "risk_score" => %{
          "overall_score" => 68,
          "risk_level" => "medium",
          "confidence" => 0.89,
          "assessed_at" => "2026-01-30T10:30:00Z"
        }
      }
    })
  end
end
