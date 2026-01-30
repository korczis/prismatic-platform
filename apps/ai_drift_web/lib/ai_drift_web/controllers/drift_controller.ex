defmodule AiDriftWeb.DriftController do
  @moduledoc """
  Drift detection API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{DriftApi, Common}

  tags ["Drift Detection"]

  operation :analyze,
    summary: "Analyze drift",
    request_body: {"Drift analysis request", "application/json", DriftApi.DriftAnalysisRequest},
    responses: [
      ok: {"Drift analysis response", "application/json", DriftApi.DriftAnalysisResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  POST /api/v1/drift/analyze
  Analyze drift for given system
  """
  def analyze(conn, params) do
    # TODO: Integrate with AiDrift.Detection.DriftDetector
    detection_id = Ecto.UUID.generate()

    json(conn, %{
      detection: %{
        id: detection_id,
        system_id: params["system_id"],
        tenant_id: params["tenant_id"],
        detected: false,
        magnitude: 0.12,
        confidence: 0.85,
        algorithm: params["algorithm"] || "auto",
        detected_at: DateTime.utc_now() |> DateTime.to_iso8601()
      },
      recommendations: [
        "Continue monitoring",
        "No immediate action required"
      ]
    })
  end

  operation :index,
    summary: "List drift detections",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      detected: [in: :query, type: :boolean, description: "Filter by detection status"]
    ],
    responses: [
      ok: {"Drift detections", "application/json", %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          detections: %OpenApiSpex.Schema{type: :array, items: DriftApi.DriftDetection}
        }
      }}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/drift/detections
  List drift detection history
  """
  def index(conn, _params) do
    # TODO: Integrate with drift detection storage
    json(conn, %{detections: []})
  end
end
