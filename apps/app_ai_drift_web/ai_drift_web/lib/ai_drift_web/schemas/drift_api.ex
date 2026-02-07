defmodule AppAiDriftWeb.Schemas.DriftApi do
  @moduledoc """
  OpenAPI schemas for drift detection
  """

  alias OpenApiSpex.Schema

  defmodule DriftDetection do
    @moduledoc "Drift detection result"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DriftDetection",
      description: "Result of drift detection analysis",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        detected: %Schema{type: :boolean, description: "Whether drift was detected"},
        magnitude: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Drift magnitude (0.0-1.0)"
        },
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Detection confidence (0.0-1.0)"
        },
        algorithm: %Schema{
          type: :string,
          enum: [:ks_test, :psi, :jensen_shannon, :wasserstein, :anderson_darling],
          description: "Detection algorithm used"
        },
        details: %Schema{
          type: :object,
          properties: %{
            statistic: %Schema{type: :number, format: :float},
            p_value: %Schema{type: :number, format: :float},
            threshold: %Schema{type: :number, format: :float}
          }
        },
        detected_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :system_id, :tenant_id, :detected, :magnitude, :confidence, :algorithm],
      example: %{
        id: "c2ggde99-9e2c-6gh0-dd8f-8dd1df602c33",
        system_id: "model-v2",
        tenant_id: "tenant-123",
        detected: true,
        magnitude: 0.45,
        confidence: 0.97,
        algorithm: "ks_test",
        details: %{
          statistic: 0.23,
          p_value: 0.001,
          threshold: 0.95
        },
        detected_at: "2026-01-30T12:30:00Z"
      }
    })
  end

  defmodule DriftAnalysisRequest do
    @moduledoc "Drift analysis request"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DriftAnalysisRequest",
      description: "Request to analyze drift",
      type: :object,
      properties: %{
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        algorithm: %Schema{
          type: :string,
          enum: [:ks_test, :psi, :jensen_shannon, :wasserstein, :anderson_darling, :auto]
        },
        baseline_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Baseline to compare against"
        },
        window_size: %Schema{type: :integer, description: "Number of recent events to analyze"}
      },
      required: [:system_id, :tenant_id],
      example: %{
        system_id: "model-v2",
        tenant_id: "tenant-123",
        algorithm: "auto",
        window_size: 1000
      }
    })
  end

  defmodule DriftAnalysisResponse do
    @moduledoc "Drift analysis response"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DriftAnalysisResponse",
      description: "Response from drift analysis",
      type: :object,
      properties: %{
        detection: DriftDetection,
        recommendations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Recommended actions"
        }
      },
      required: [:detection],
      example: %{
        detection: %{
          id: "c2ggde99-9e2c-6gh0-dd8f-8dd1df602c33",
          detected: true,
          magnitude: 0.45,
          confidence: 0.97,
          algorithm: "ks_test"
        },
        recommendations: [
          "Review recent model changes",
          "Investigate input data quality",
          "Consider retraining with recent data"
        ]
      }
    })
  end
end
