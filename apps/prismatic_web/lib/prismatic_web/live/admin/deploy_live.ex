defmodule PrismaticWeb.Admin.DeployLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Deploy
  alias PrismaticWeb.Health

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "deployment_events")
    end

    {:ok,
     assign(socket,
       deployments: list_recent_deployments(),
       current_version: Deploy.get_current_version(),
       pipeline_status: Deploy.get_pipeline_status(),
       deployment_logs: [],
       health_status: get_health_status(),
       page_title: "Deployment Management"
     )}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_rollback", %{"version" => version}, socket) do
    case Deploy.trigger_rollback(version) do
      {:ok, rollback_id} ->
        {:noreply,
         socket
         |> put_flash(:info, "Rollback initiated to version #{version} (ID: #{rollback_id})")
         |> assign(:deployments, list_recent_deployments())}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Rollback failed: #{reason}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_deployments", _params, socket) do
    {:noreply,
     assign(socket,
       deployments: list_recent_deployments(),
       pipeline_status: Deploy.get_pipeline_status(),
       health_status: get_health_status()
     )}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_health_check", _params, socket) do
    health_result = Health.check_all_components()

    {:noreply,
     socket
     |> assign(:health_status, health_result)
     |> put_flash(:info, "Health check completed - #{health_result.overall}")}
  end

  @impl true
  def handle_info({:deployment_log, log_entry}, socket) do
    {:noreply, update(socket, :deployment_logs, &[log_entry | Enum.take(&1, 99)])}
  end

  def handle_info({:deployment_status, status}, socket) do
    {:noreply, assign(socket, :pipeline_status, status)}
  end

  def handle_info({:deployment_completed, _deployment}, socket) do
    {:noreply,
     assign(socket,
       deployments: list_recent_deployments(),
       current_version: Deploy.get_current_version(),
       pipeline_status: Deploy.get_pipeline_status()
     )}
  end

  defp list_recent_deployments do
    Deploy.list_deployments(limit: 20)
  end

  defp get_health_status do
    Health.check_all_components()
  end

  defp format_duration(nil), do: "N/A"

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp status_color("success"), do: "text-green-600 bg-green-100"
  defp status_color("failed"), do: "text-red-600 bg-red-100"
  defp status_color("in_progress"), do: "text-yellow-600 bg-yellow-100"
  defp status_color("rolled_back"), do: "text-purple-600 bg-purple-100"
  defp status_color(_), do: "text-gray-600 bg-gray-100"

  defp health_status_color("healthy"), do: "text-green-600"
  defp health_status_color("degraded"), do: "text-yellow-600"
  defp health_status_color("unhealthy"), do: "text-red-600"
  defp health_status_color(_), do: "text-gray-600"
end
