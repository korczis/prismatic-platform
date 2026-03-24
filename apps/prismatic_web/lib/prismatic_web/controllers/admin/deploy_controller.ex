# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.Admin.DeployController do
  @moduledoc """
  Admin controller for deployment management, history, and recovery operations.
  """
  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticWeb.Deploy
  alias PrismaticWeb.Health
  alias PrismaticWeb.Telemetry.Deployment

  tags(["Deployment Management"])

  operation(:list_deployments,
    summary: "List deployment history",
    responses: [
      ok:
        {"Deployment history", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             deployments: %OpenApiSpex.Schema{
               type: :array,
               items: %OpenApiSpex.Schema{
                 type: :object,
                 properties: %{
                   id: %OpenApiSpex.Schema{type: :string},
                   deployment_id: %OpenApiSpex.Schema{type: :string},
                   version: %OpenApiSpex.Schema{type: :string},
                   status: %OpenApiSpex.Schema{type: :string},
                   started_at: %OpenApiSpex.Schema{type: :string, format: :datetime},
                   completed_at: %OpenApiSpex.Schema{type: :string, format: :datetime},
                   duration_seconds: %OpenApiSpex.Schema{type: :integer}
                 }
               }
             }
           }
         }}
    ]
  )

  @spec list_deployments(term(), term()) :: list()
  def list_deployments(conn, _params) do
    deployments = Deploy.list_deployments()
    render(conn, :index, deployments: deployments)
  end

  operation(:create_deployment,
    summary: "Create deployment record",
    request_body:
      {"Deployment data", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         properties: %{
           deployment_id: %OpenApiSpex.Schema{type: :string},
           version: %OpenApiSpex.Schema{type: :string},
           status: %OpenApiSpex.Schema{type: :string},
           pipeline_id: %OpenApiSpex.Schema{type: :string},
           metadata: %OpenApiSpex.Schema{type: :object}
         },
         required: [:deployment_id, :version, :status]
       }},
    responses: [
      created:
        {"Deployment created", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             id: %OpenApiSpex.Schema{type: :string},
             deployment_id: %OpenApiSpex.Schema{type: :string},
             status: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec create_deployment(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_deployment(conn, params) do
    case Deploy.create_deployment(params) do
      {:ok, deployment} ->
        # Emit telemetry event
        Deployment.emit_deployment_started(
          deployment.version,
          deployment.deployment_id
        )

        conn
        |> put_status(:created)
        |> render(:show, deployment: deployment)

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, changeset: changeset)
    end
  end

  operation(:update_deployment,
    summary: "Update deployment record",
    parameters: [
      deployment_id: [in: :path, type: :string, description: "Deployment ID", required: true]
    ],
    request_body:
      {"Deployment update", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         properties: %{
           status: %OpenApiSpex.Schema{type: :string},
           completed_at: %OpenApiSpex.Schema{type: :string, format: :datetime},
           duration_seconds: %OpenApiSpex.Schema{type: :integer}
         }
       }},
    responses: [
      ok:
        {"Deployment updated", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             id: %OpenApiSpex.Schema{type: :string},
             status: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec update_deployment(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_deployment(conn, %{"deployment_id" => deployment_id} = params) do
    case Deploy.get_deployment_by_deployment_id(deployment_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> render(:error, error: "Deployment not found")

      deployment ->
        case Deploy.update_deployment(deployment, params) do
          {:ok, updated_deployment} ->
            # Emit telemetry event based on status
            case updated_deployment.status do
              "success" ->
                Deployment.emit_deployment_completed(
                  updated_deployment.version,
                  updated_deployment.deployment_id,
                  updated_deployment.duration_seconds || 0
                )

              "failed" ->
                Deployment.emit_deployment_failed(
                  updated_deployment.version,
                  updated_deployment.deployment_id,
                  "Deployment failed"
                )

              _ ->
                :ok
            end

            render(conn, :show, deployment: updated_deployment)

          {:error, changeset} ->
            conn
            |> put_status(:unprocessable_entity)
            |> render(:error, changeset: changeset)
        end
    end
  end

  operation(:trigger_rollback,
    summary: "Trigger rollback to specific version",
    request_body:
      {"Rollback request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         properties: %{
           version: %OpenApiSpex.Schema{type: :string}
         },
         required: [:version]
       }},
    responses: [
      accepted:
        {"Rollback initiated", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             rollback_id: %OpenApiSpex.Schema{type: :string},
             from_version: %OpenApiSpex.Schema{type: :string},
             to_version: %OpenApiSpex.Schema{type: :string}
           }
         }},
      unprocessable_entity:
        {"Rollback failed", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             error: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec trigger_rollback(term(), term()) :: term()
  def trigger_rollback(conn, %{"version" => version}) do
    case Deploy.trigger_rollback(version) do
      {:ok, rollback_id} ->
        # Log audit event
        PrismaticWeb.Ops.AuditStore.log_event(%{
          action: "rollback_triggered",
          resource: "deployment",
          metadata: %{
            target_version: version,
            rollback_id: rollback_id,
            user_id: get_current_user_id(conn)
          }
        })

        conn
        |> put_status(:accepted)
        |> render(:rollback, %{
          rollback_id: rollback_id,
          from_version: Deploy.get_current_version(),
          to_version: version
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, error: reason)
    end
  end

  operation(:get_health_ready,
    summary: "Health check for deployment readiness",
    responses: [
      ok:
        {"System ready", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             status: %OpenApiSpex.Schema{type: :string},
             checks: %OpenApiSpex.Schema{
               type: :array,
               items: %OpenApiSpex.Schema{
                 type: :object,
                 properties: %{
                   component: %OpenApiSpex.Schema{type: :string},
                   status: %OpenApiSpex.Schema{type: :string},
                   response_time_ms: %OpenApiSpex.Schema{type: :integer}
                 }
               }
             }
           }
         }},
      service_unavailable:
        {"System not ready", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             status: %OpenApiSpex.Schema{type: :string},
             error: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec get_health_ready(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_health_ready(conn, _params) do
    health_result = Health.check_all_components()

    status_code = if health_result.overall == "healthy", do: 200, else: 503

    conn
    |> put_status(status_code)
    |> render(:health, health: health_result)
  end

  operation(:get_pipeline_status,
    summary: "Get current pipeline status",
    responses: [
      ok:
        {"Pipeline status", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             status: %OpenApiSpex.Schema{type: :string},
             current_version: %OpenApiSpex.Schema{type: :string},
             last_deploy_time: %OpenApiSpex.Schema{type: :string, format: :datetime}
           }
         }}
    ]
  )

  @spec get_pipeline_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_pipeline_status(conn, _params) do
    status = Deploy.get_pipeline_status()
    render(conn, :pipeline_status, status: status)
  end

  # Helper function to get current user ID from connection
  defp get_current_user_id(conn) do
    case Map.get(conn.assigns, :current_user) do
      %{id: id} -> id
      _ -> "system"
    end
  end
end
