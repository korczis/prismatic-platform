defmodule AppAiDriftWeb.Schemas.AlertApi do
  @moduledoc """
  OpenAPI schemas for alert management
  """

  alias OpenApiSpex.Schema

  defmodule Alert do
    @moduledoc "Alert schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Alert",
      description: "Drift detection alert",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        alert_type: %Schema{
          type: :string,
          enum: [:drift_detected, :high_risk, :confidence_drop, :anomaly],
          description: "Type of alert"
        },
        severity: %Schema{
          type: :string,
          enum: [:critical, :high, :medium, :low],
          description: "Alert severity"
        },
        message: %Schema{type: :string, description: "Alert message"},
        details: %Schema{
          type: :object,
          description: "Alert-specific details",
          additionalProperties: true
        },
        threshold: %Schema{
          type: :number,
          format: :float,
          description: "Threshold that triggered alert"
        },
        actual_value: %Schema{
          type: :number,
          format: :float,
          description: "Actual value that exceeded threshold"
        },
        webhook_url: %Schema{type: :string, format: :uri, description: "Webhook for delivery"},
        status: %Schema{
          type: :string,
          enum: [:pending, :sent, :acknowledged, :resolved],
          description: "Alert status"
        },
        created_at: %Schema{type: :string, format: :"date-time"},
        acknowledged_at: %Schema{type: :string, format: :"date-time"},
        resolved_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :system_id, :tenant_id, :alert_type, :severity, :message, :status],
      example: %{
        id: "e4iifg11-1g4e-8ij2-ff0h-0ff3fh824e55",
        system_id: "model-v2",
        tenant_id: "tenant-123",
        alert_type: "drift_detected",
        severity: "high",
        message: "Significant drift detected in model predictions",
        details: %{
          drift_magnitude: 0.45,
          algorithm: "ks_test",
          confidence: 0.97
        },
        threshold: 0.30,
        actual_value: 0.45,
        webhook_url: "https://example.com/webhooks/drift",
        status: "sent",
        created_at: "2026-01-30T12:30:00Z",
        acknowledged_at: nil,
        resolved_at: nil
      }
    })
  end

  defmodule AlertRequest do
    @moduledoc "Alert configuration request"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AlertRequest",
      description: "Request to configure alert",
      type: :object,
      properties: %{
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        alert_type: %Schema{
          type: :string,
          enum: [:drift_detected, :high_risk, :confidence_drop, :anomaly]
        },
        severity: %Schema{
          type: :string,
          enum: [:critical, :high, :medium, :low]
        },
        threshold: %Schema{type: :number, format: :float},
        webhook_url: %Schema{type: :string, format: :uri}
      },
      required: [:system_id, :tenant_id, :alert_type, :severity, :threshold],
      example: %{
        system_id: "model-v2",
        tenant_id: "tenant-123",
        alert_type: "drift_detected",
        severity: "high",
        threshold: 0.30,
        webhook_url: "https://example.com/webhooks/drift"
      }
    })
  end

  defmodule AlertResponse do
    @moduledoc "Alert response"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AlertResponse",
      description: "Response with alert details",
      type: :object,
      properties: %{
        alert: Alert,
        message: %Schema{type: :string}
      },
      required: [:alert],
      example: %{
        alert: %{
          id: "e4iifg11-1g4e-8ij2-ff0h-0ff3fh824e55",
          system_id: "model-v2",
          alert_type: "drift_detected",
          severity: "high",
          status: "pending"
        },
        message: "Alert configured successfully"
      }
    })
  end
end
