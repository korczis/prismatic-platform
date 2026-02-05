defmodule AiDriftWeb.AlertController do
  @moduledoc """
  Alert management API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{AlertApi, Common}

  tags(["Alerts"])

  operation(:create,
    summary: "Configure alert",
    request_body: {"Alert request", "application/json", AlertApi.AlertRequest},
    responses: [
      ok: {"Alert response", "application/json", AlertApi.AlertResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  POST /api/v1/alerts
  Configure new alert
  """
  def create(conn, params) do
    case AiDrift.Alerting.AlertManager.create_alert(params) do
      {:ok, alert} ->
        json(conn, %{
          alert: format_alert_response(alert),
          message: "Alert configured successfully"
        })

      {:error, %Ecto.Changeset{} = changeset} ->
        errors = format_changeset_errors(changeset)

        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          error: %{
            code: "validation_error",
            message: "Invalid alert configuration",
            details: errors
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          error: %{
            code: "alert_creation_failed",
            message: "Failed to create alert",
            details: inspect(reason)
          }
        })
    end
  end

  operation(:index,
    summary: "List alerts",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      severity: [in: :query, type: :string, description: "Filter by severity"],
      status: [in: :query, type: :string, description: "Filter by status"]
    ],
    responses: [
      ok:
        {"Alerts", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             alerts: %OpenApiSpex.Schema{type: :array, items: AlertApi.Alert}
           }
         }}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/alerts
  List all alerts
  """
  def index(conn, params) do
    filters = build_alert_filters(params)

    case AiDrift.Alerting.AlertManager.list_alerts(filters) do
      {:ok, alerts} ->
        formatted_alerts = Enum.map(alerts, &format_alert_response/1)

        json(conn, %{alerts: formatted_alerts})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            code: "list_alerts_failed",
            message: "Failed to retrieve alerts",
            details: inspect(reason)
          }
        })
    end
  end

  operation(:show,
    summary: "Get alert details",
    parameters: [
      id: [in: :path, type: :string, description: "Alert ID"]
    ],
    responses: [
      ok: {"Alert", "application/json", AlertApi.Alert},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/alerts/:id
  Get specific alert details
  """
  def show(conn, %{"id" => id} = params) do
    # Get tenant_id from query params or headers
    tenant_id = params["tenant_id"] || get_req_header(conn, "x-tenant-id") |> List.first()

    if tenant_id do
      case AiDrift.Alerting.AlertManager.get_alert(id, tenant_id) do
        {:ok, alert} ->
          json(conn, format_alert_response(alert))

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: %{
              code: "not_found",
              message: "Alert not found"
            }
          })
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{
          code: "missing_tenant_id",
          message: "Tenant ID is required"
        }
      })
    end
  end

  operation(:update,
    summary: "Update alert",
    parameters: [
      id: [in: :path, type: :string, description: "Alert ID"]
    ],
    request_body:
      {"Alert update", "application/json",
       %OpenApiSpex.Schema{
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
  )

  @doc """
  PUT /api/v1/alerts/:id
  Update alert status
  """
  def update(conn, %{"id" => id} = params) do
    # Get tenant_id from params or headers
    tenant_id = params["tenant_id"] || get_req_header(conn, "x-tenant-id") |> List.first()

    if tenant_id do
      # Remove routing params before passing to update
      updates = Map.drop(params, ["id", "tenant_id"])

      case AiDrift.Alerting.AlertManager.update_alert(id, tenant_id, updates) do
        {:ok, alert} ->
          json(conn, %{
            alert: format_alert_response(alert),
            message: "Alert updated successfully"
          })

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: %{
              code: "not_found",
              message: "Alert not found"
            }
          })

        {:error, reason} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{
            error: %{
              code: "update_failed",
              message: "Failed to update alert",
              details: inspect(reason)
            }
          })
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{
          code: "missing_tenant_id",
          message: "Tenant ID is required"
        }
      })
    end
  end

  # Private helper functions

  defp build_alert_filters(params) do
    Enum.reduce(params, %{}, fn
      {"system_id", value}, acc -> Map.put(acc, :system_id, value)
      {"severity", value}, acc -> Map.put(acc, :severity, value)
      {"status", value}, acc -> Map.put(acc, :status, value)
      {"tenant_id", value}, acc -> Map.put(acc, :tenant_id, value)
      _, acc -> acc
    end)
  end

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end

  defp format_alert_response(alert) do
    metadata = alert.metadata || %{}

    %{
      id: alert.id,
      system_id: alert.system_id,
      tenant_id: alert.tenant_id,
      alert_type: alert.alert_type,
      severity: alert.severity,
      # Map schema fields back to API fields
      name: alert.title,
      description: alert.message,
      # Extract from metadata
      threshold: metadata["threshold"] || metadata[:threshold],
      conditions: metadata["conditions"] || metadata[:conditions],
      webhook_url: metadata["webhook_url"] || metadata[:webhook_url],
      email_recipients: metadata["email_recipients"] || metadata[:email_recipients] || [],
      slack_channel: metadata["slack_channel"] || metadata[:slack_channel],
      enabled: metadata["enabled"] || metadata[:enabled] || true,
      # Map schema status back - open -> active for backward compatibility
      status: if(alert.status == "open", do: "active", else: alert.status),
      created_at: DateTime.to_iso8601(alert.inserted_at),
      updated_at: DateTime.to_iso8601(alert.updated_at)
    }
  end
end
