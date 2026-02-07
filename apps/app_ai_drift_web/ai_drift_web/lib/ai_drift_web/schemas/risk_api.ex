defmodule AppAiDriftWeb.Schemas.RiskApi do
  @moduledoc """
  OpenAPI schemas for risk assessment
  """

  alias OpenApiSpex.Schema

  defmodule RiskComponent do
    @moduledoc "Risk component schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RiskComponent",
      description: "Individual risk component",
      type: :object,
      properties: %{
        name: %Schema{type: :string},
        score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        weight: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
        evidence: %Schema{type: :array, items: %Schema{type: :string}}
      },
      required: [:name, :score, :weight],
      example: %{
        name: "drift_magnitude",
        score: 0.45,
        weight: 0.30,
        evidence: ["KS test statistic: 0.23", "P-value: 0.001"]
      }
    })
  end

  defmodule RiskScore do
    @moduledoc "Risk score schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RiskScore",
      description: "Comprehensive risk assessment",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        score: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Overall risk score (0.0-1.0)"
        },
        severity: %Schema{
          type: :string,
          enum: [:critical, :high, :medium, :low, :negligible],
          description: "Risk severity level"
        },
        components: %Schema{
          type: :array,
          items: RiskComponent,
          description: "Individual risk components"
        },
        recommendations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Risk mitigation recommendations"
        },
        calculated_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :system_id, :tenant_id, :score, :severity, :components],
      example: %{
        id: "d3hhef00-0f3d-7hi1-ee9g-9ee2eg713d44",
        system_id: "model-v2",
        tenant_id: "tenant-123",
        score: 0.72,
        severity: "high",
        components: [
          %{
            name: "drift_magnitude",
            score: 0.45,
            weight: 0.30,
            evidence: ["KS statistic: 0.23"]
          },
          %{
            name: "confidence_impact",
            score: 0.85,
            weight: 0.25,
            evidence: ["Confidence drop: 15%"]
          }
        ],
        recommendations: [
          "Immediate investigation required",
          "Consider model rollback",
          "Review recent deployment changes"
        ],
        calculated_at: "2026-01-30T12:35:00Z"
      }
    })
  end
end
