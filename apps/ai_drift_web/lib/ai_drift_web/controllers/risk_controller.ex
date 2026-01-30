defmodule AiDriftWeb.RiskController do
  @moduledoc """
  Risk assessment API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{RiskApi, Common}

  tags ["Risk Assessment"]

  operation :show,
    summary: "Get risk assessment",
    parameters: [
      system_id: [in: :query, type: :string, description: "System ID", required: true],
      tenant_id: [in: :query, type: :string, description: "Tenant ID", required: true]
    ],
    responses: [
      ok: {"Risk score", "application/json", RiskApi.RiskScore},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/risk
  Get current risk assessment for system
  """
  def show(conn, params) do
    # TODO: Integrate with AiDrift.Risk.RiskScorer
    risk_id = Ecto.UUID.generate()

    json(conn, %{
      id: risk_id,
      system_id: params["system_id"],
      tenant_id: params["tenant_id"],
      score: 0.25,
      severity: "low",
      components: [
        %{
          name: "drift_magnitude",
          score: 0.12,
          weight: 0.30,
          evidence: ["No significant drift detected"]
        },
        %{
          name: "confidence_impact",
          score: 0.15,
          weight: 0.25,
          evidence: ["Stable confidence levels"]
        }
      ],
      recommendations: [
        "Continue standard monitoring",
        "No immediate action required"
      ],
      calculated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end

  operation :index,
    summary: "List risk scores",
    parameters: [
      severity: [in: :query, type: :string, description: "Filter by severity"]
    ],
    responses: [
      ok: {"Risk scores", "application/json", %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          risk_scores: %OpenApiSpex.Schema{type: :array, items: RiskApi.RiskScore}
        }
      }}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/risk/history
  List historical risk scores
  """
  def index(conn, _params) do
    # TODO: Integrate with risk score storage
    json(conn, %{risk_scores: []})
  end
end
