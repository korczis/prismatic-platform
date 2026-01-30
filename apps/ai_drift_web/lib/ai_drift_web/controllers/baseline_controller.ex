defmodule AiDriftWeb.BaselineController do
  @moduledoc """
  Baseline management API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{BaselineApi, Common}

  tags ["Baselines"]

  operation :create,
    summary: "Create baseline",
    request_body: {"Baseline request", "application/json", BaselineApi.BaselineRequest},
    responses: [
      ok: {"Baseline response", "application/json", BaselineApi.BaselineResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  POST /api/v1/baselines
  Create new statistical baseline
  """
  def create(conn, params) do
    # TODO: Integrate with AiDrift.Detection.BaselineManager
    baseline_id = Ecto.UUID.generate()

    json(conn, %{
      baseline: %{
        id: baseline_id,
        system_id: params["system_id"],
        tenant_id: params["tenant_id"],
        baseline_type: params["baseline_type"],
        statistics: %{
          mean: 0.75,
          std: 0.12,
          min: 0.45,
          max: 0.95
        },
        event_count: 0,
        created_at: DateTime.utc_now() |> DateTime.to_iso8601()
      },
      message: "Baseline created successfully"
    })
  end

  operation :index,
    summary: "List baselines",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      baseline_type: [in: :query, type: :string, description: "Filter by baseline type"]
    ],
    responses: [
      ok: {"Baselines", "application/json", %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          baselines: %OpenApiSpex.Schema{type: :array, items: BaselineApi.Baseline}
        }
      }}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/baselines
  List all baselines
  """
  def index(conn, _params) do
    # TODO: Integrate with baseline storage
    json(conn, %{baselines: []})
  end

  operation :show,
    summary: "Get baseline details",
    parameters: [
      id: [in: :path, type: :string, description: "Baseline ID"]
    ],
    responses: [
      ok: {"Baseline", "application/json", BaselineApi.Baseline},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/baselines/:id
  Get specific baseline details
  """
  def show(conn, %{"id" => _id}) do
    # TODO: Integrate with baseline storage
    conn
    |> put_status(:not_found)
    |> json(%{
      error: %{
        code: "not_found",
        message: "Baseline not found"
      }
    })
  end
end
