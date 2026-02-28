defmodule PrismaticWeb.Telemetry.Deployment do
  @moduledoc """
  Deployment-related telemetry events for monitoring and alerting.
  """

  @doc """
  Emits a deployment started event.
  """
  @spec emit_deployment_started(term(), term()) :: term()
  def emit_deployment_started(version, deployment_id) do
    :telemetry.execute(
      [:deployment, :started],
      %{count: 1},
      %{version: version, deployment_id: deployment_id}
    )
  end

  @doc """
  Emits a deployment completed event.
  """
  @spec emit_deployment_completed(term(), term(), term()) :: term()
  def emit_deployment_completed(version, deployment_id, duration_ms) do
    :telemetry.execute(
      [:deployment, :completed],
      %{duration: duration_ms},
      %{version: version, deployment_id: deployment_id}
    )
  end

  @doc """
  Emits a deployment failed event.
  """
  @spec emit_deployment_failed(term(), term(), term()) :: term()
  def emit_deployment_failed(version, deployment_id, reason) do
    :telemetry.execute(
      [:deployment, :failed],
      %{count: 1},
      %{version: version, deployment_id: deployment_id, reason: reason}
    )
  end

  @doc """
  Emits a rollback triggered event.
  """
  @spec emit_rollback_triggered(term(), term(), term()) :: term()
  def emit_rollback_triggered(from_version, to_version, rollback_id) do
    :telemetry.execute(
      [:deployment, :rollback, :triggered],
      %{count: 1},
      %{from_version: from_version, to_version: to_version, rollback_id: rollback_id}
    )
  end

  @doc """
  Emits a rollback completed event.
  """
  @spec emit_rollback_completed(term(), term(), term(), term()) :: term()
  def emit_rollback_completed(from_version, to_version, rollback_id, duration_ms) do
    :telemetry.execute(
      [:deployment, :rollback, :completed],
      %{duration: duration_ms},
      %{from_version: from_version, to_version: to_version, rollback_id: rollback_id}
    )
  end

  @doc """
  Emits a health check event.
  """
  @spec emit_health_check(term(), term(), term()) :: term()
  def emit_health_check(component, status, response_time_ms) do
    :telemetry.execute(
      [:deployment, :health_check],
      %{response_time: response_time_ms},
      %{component: component, status: status}
    )
  end

  @doc """
  Emits a pipeline status change event.
  """
  @spec emit_pipeline_status_change(term(), term(), term()) :: term()
  def emit_pipeline_status_change(old_status, new_status, version) do
    :telemetry.execute(
      [:deployment, :pipeline, :status_change],
      %{count: 1},
      %{old_status: old_status, new_status: new_status, version: version}
    )
  end
end
