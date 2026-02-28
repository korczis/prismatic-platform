defmodule PrismaticWeb.Deploy do
  @moduledoc """
  Deployment management context for CI/CD operations.
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Deployment

  @spec list_deployments(term()) :: list()
  def list_deployments(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    Deployment
    |> order_by([d], desc: d.started_at)
    |> limit(^limit)
    |> Repo.all()
  end

  def get_deployment!(id), do: Repo.get!(Deployment, id)

  @spec get_deployment_by_deployment_id(term()) :: {:ok, term()} | {:error, term()}
  def get_deployment_by_deployment_id(deployment_id) do
    Repo.get_by(Deployment, deployment_id: deployment_id)
  end

  @spec create_deployment(term()) :: {:ok, term()} | {:error, term()}
  def create_deployment(attrs \\ %{}) do
    %Deployment{}
    |> Map.merge(attrs)
    |> Deployment.create_changeset()
    |> Repo.insert()
  end

  @spec update_deployment(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_deployment(%Deployment{} = deployment, attrs) do
    deployment
    |> Deployment.complete_changeset(attrs)
    |> Repo.update()
  end

  @spec get_current_version() :: {:ok, term()} | {:error, term()}
  def get_current_version do
    case get_latest_successful_deployment() do
      %Deployment{version: version} -> version
      nil -> "unknown"
    end
  end

  @spec get_latest_successful_deployment() :: {:ok, term()} | {:error, term()}
  def get_latest_successful_deployment do
    Deployment
    |> where([d], d.status == "success")
    |> order_by([d], desc: d.completed_at)
    |> limit(1)
    |> Repo.one()
  end

  @spec trigger_rollback(term()) :: term()
  def trigger_rollback(target_version) do
    current_version = get_current_version()

    if current_version == target_version do
      {:error, "Cannot rollback to current version"}
    else
      rollback_id = generate_rollback_id()

      # Record rollback event
      create_rollback_event(%{
        rollback_id: rollback_id,
        from_version: current_version,
        to_version: target_version,
        reason: "manual_rollback",
        triggered_by: "admin",
        status: "in_progress"
      })

      # Emit telemetry event
      PrismaticWeb.Telemetry.Deployment.emit_rollback_triggered(
        current_version,
        target_version,
        rollback_id
      )

      {:ok, rollback_id}
    end
  end

  @spec get_pipeline_status() :: {:ok, term()} | {:error, term()}
  def get_pipeline_status do
    latest = get_latest_deployment()

    %{
      status: (latest && latest.status) || "unknown",
      last_deploy_time: (latest && latest.completed_at) || (latest && latest.started_at),
      current_version: get_current_version()
    }
  end

  defp get_latest_deployment do
    Deployment
    |> order_by([d], desc: d.started_at)
    |> limit(1)
    |> Repo.one()
  end

  defp generate_rollback_id do
    "rollback_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp create_rollback_event(attrs) do
    require Logger

    Logger.info("Rollback event created: #{inspect(attrs)}")
    {:ok, attrs}
  end
end
