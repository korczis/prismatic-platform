defmodule PrismaticWeb.BillingHealthController do
  @moduledoc """
  Health check endpoints for billing subsystem.

  Provides monitoring endpoints for:
  - Billing supervisor status
  - Worker health checks
  - EventIdempotence cache status
  - Subscription sync status

  Used for monitoring dashboards and alerting systems.
  """

  use PrismaticWeb, :controller

  require Logger

  @doc """
  GET /api/billing/health

  Returns comprehensive health status of billing subsystem.
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    health_status = %{
      status: "healthy",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      components: %{
        supervisor: check_supervisor(),
        subscription_sync: check_subscription_sync_worker(),
        usage_metering: check_usage_metering_worker(),
        telemetry: check_telemetry_reporter(),
        idempotence_cache: check_idempotence_cache()
      },
      metrics: get_billing_metrics()
    }

    overall_status =
      if all_healthy?(health_status.components) do
        "healthy"
      else
        "degraded"
      end

    conn
    |> put_status(if overall_status == "healthy", do: :ok, else: :service_unavailable)
    |> json(Map.put(health_status, :status, overall_status))
  end

  @doc """
  GET /api/billing/health/supervisor

  Returns supervisor tree status.
  """
  @spec supervisor_status(term(), term()) :: term()
  def supervisor_status(conn, _params) do
    status = check_supervisor()

    conn
    |> put_status(if status.healthy, do: :ok, else: :service_unavailable)
    |> json(status)
  end

  # Private Functions

  defp check_supervisor do
    case Process.whereis(PrismaticWeb.Billing.Supervisor) do
      nil ->
        %{
          healthy: false,
          status: "not_running",
          message: "Billing supervisor is not running"
        }

      pid ->
        children = Supervisor.which_children(PrismaticWeb.Billing.Supervisor)

        %{
          healthy: true,
          status: "running",
          pid: inspect(pid),
          children_count: length(children),
          children:
            Enum.map(children, fn {id, child_pid, type, _modules} ->
              %{
                id: id,
                pid: inspect(child_pid),
                type: type,
                status: if(is_pid(child_pid), do: "running", else: "stopped")
              }
            end)
        }
    end
  end

  defp check_subscription_sync_worker do
    case Process.whereis(PrismaticWeb.Billing.SubscriptionSyncWorker) do
      nil ->
        %{healthy: false, status: "not_running"}

      _pid ->
        %{healthy: true, status: "running"}
    end
  end

  defp check_usage_metering_worker do
    case Process.whereis(PrismaticWeb.Billing.UsageMeteringWorker) do
      nil ->
        %{healthy: false, status: "not_running"}

      _pid ->
        %{healthy: true, status: "running"}
    end
  end

  defp check_telemetry_reporter do
    case Process.whereis(PrismaticWeb.Billing.TelemetryReporter) do
      nil ->
        %{healthy: false, status: "not_running"}

      _pid ->
        %{healthy: true, status: "running"}
    end
  end

  defp check_idempotence_cache do
    case :ets.whereis(:billing_event_idempotence) do
      :undefined ->
        %{
          healthy: false,
          status: "cache_not_initialized",
          message: "EventIdempotence ETS table not found"
        }

      _table ->
        info = :ets.info(:billing_event_idempotence)
        size = Keyword.get(info, :size, 0)

        %{
          healthy: true,
          status: "initialized",
          cache_size: size,
          memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
        }
    end
  end

  defp get_billing_metrics do
    %{
      active_subscriptions: count_active_subscriptions(),
      trialing_subscriptions: count_trialing_subscriptions(),
      total_subscriptions: count_total_subscriptions()
    }
  end

  defp count_active_subscriptions do
    import Ecto.Query

    alias PrismaticWeb.Billing.Subscription
    alias PrismaticWeb.Repo

    Repo.one(from(s in Subscription, where: s.status == "active", select: count(s.id))) || 0
  rescue
    _error -> 0
  end

  defp count_trialing_subscriptions do
    import Ecto.Query

    alias PrismaticWeb.Billing.Subscription
    alias PrismaticWeb.Repo

    Repo.one(from(s in Subscription, where: s.status == "trialing", select: count(s.id))) || 0
  rescue
    _error -> 0
  end

  defp count_total_subscriptions do
    import Ecto.Query

    alias PrismaticWeb.Billing.Subscription
    alias PrismaticWeb.Repo

    Repo.one(from(s in Subscription, select: count(s.id))) || 0
  rescue
    _error -> 0
  end

  defp all_healthy?(components) do
    Enum.all?(components, fn {_key, component} ->
      Map.get(component, :healthy, false)
    end)
  end
end
