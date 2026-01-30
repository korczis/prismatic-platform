defmodule AiDriftWeb.AlertController do
  @moduledoc """
  Alert management API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{AlertApi, Common}

  tags ["Alerts"]

  operation :create,
    summary: "Configure alert",
    request_body: {"Alert request", "application/json", AlertApi.AlertRequest},
    responses: [
      ok: {"Alert response", "application/json", AlertApi.AlertResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  POST /api/v1/alerts
  Configure new alert
  """
  def create(conn, params) do
    # TODO: Integrate with AiDrift.Alerting.AlertManager
    alert_id = Ecto.UUID.generate()

    json(conn, %{
      alert: %{
        id: alert_id,
        system_id: params["system_id"],
        tenant_id: params["tenant_id"],
        alert_type: params["alert_type"],
        severity: params["severity"],
        message: "Alert configured",
        threshold: params["threshold"],
        webhook_url: params["webhook_url"],
        status: "pending",
        created_at: DateTime.utc_now() |> DateTime.to_iso8601()
      },
      message: "Alert configured successfully"
    })
  end

  operation :index,
    summary: "List alerts",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      severity: [in: :query, type: :string, description: "Filter by severity"],
      status: [in: :query, type: :string, description: "Filter by status"]
    ],
    responses: [
      ok: {"Alerts", "application/json", %OpenApiSpex.Schema{
        type: :object,
        properties: %{
          alerts: %OpenApiSpex.Schema{type: :array, items: AlertApi.Alert}
        }
      }}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/alerts
  List all alerts
  """
  def index(conn, _params) do
    # TODO: Integrate with alert storage
    json(conn, %{alerts: []})
  end

  operation :show,
    summary: "Get alert details",
    parameters: [
      id: [in: :path, type: :string, description: "Alert ID"]
    ],
    responses: [
      ok: {"Alert", "application/json", AlertApi.Alert},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/alerts/:id
  Get specific alert details
  """
  def show(conn, %{"id" => _id}) do
    # TODO: Integrate with alert storage
    conn
    |> put_status(:not_found)
    |> json(%{
      error: %{
        code: "not_found",
        message: "Alert not found"
      }
    })
  end

  operation :update,
    summary: "Update alert",
    parameters: [
      id: [in: :path, type: :string, description: "Alert ID"]
    ],
    request_body: {"Alert update", "application/json", %OpenApiSpex.Schema{
      type: :object,
      properties: %{
        status: %OpenApiSpex.Schema{
          type: :string,
          enum: [:pending, :sent, :acknowledged, :resolved]
        }
      }
    }},
    responses: [
      ok: {"Alert response", "application/json", AlertApi.AlertResponse},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  PUT /api/v1/alerts/:id
  Update alert status
  """
  def update(conn, %{"id" => _id, "status" => _status}) do
    # TODO: Integrate with alert storage
    conn
    |> put_status(:not_found)
    |> json(%{
      error: %{
        code: "not_found",
        message: "Alert not found"
      }
    })
  end
end
