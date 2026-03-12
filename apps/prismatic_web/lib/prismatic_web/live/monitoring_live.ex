defmodule PrismaticWeb.MonitoringLive do
  @moduledoc """
  System monitoring dashboard for the Prismatic platform.

  Provides real-time monitoring of platform health, performance metrics,
  and operational status across all components.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "system:metrics")
      :timer.send_interval(5000, self(), :update_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "System Monitoring")
     |> assign(:metrics, get_system_metrics())
     |> assign(:alerts, get_active_alerts())
     |> assign(:uptime, get_system_uptime())}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_info(:update_metrics, socket) do
    {:noreply,
     socket
     |> assign(:metrics, get_system_metrics())
     |> assign(:alerts, get_active_alerts())
     |> assign(:uptime, get_system_uptime())}
  end

  @impl Phoenix.LiveView
  def handle_info({:metrics_update, new_metrics}, socket) do
    {:noreply, assign(socket, :metrics, new_metrics)}
  end

  defp get_system_metrics do
    %{
      cpu_usage: 23.5,
      memory_usage: 67.2,
      disk_usage: 45.8,
      network_io: %{
        bytes_in: 1_234_567,
        bytes_out: 987_654
      },
      database: %{
        connections: 8,
        active_queries: 3,
        avg_response_time: 12.3
      },
      requests: %{
        per_second: 145,
        avg_response_time: 89,
        error_rate: 0.02
      }
    }
  end

  defp get_active_alerts do
    [
      %{
        id: 1,
        severity: :warning,
        message: "Memory usage above 60%",
        timestamp: DateTime.add(DateTime.utc_now(), -300, :second)
      },
      %{
        id: 2,
        severity: :info,
        message: "Scheduled maintenance in 2 hours",
        timestamp: DateTime.add(DateTime.utc_now(), -600, :second)
      }
    ]
  end

  defp get_system_uptime do
    # Mock uptime - in production this would calculate actual system uptime
    %{
      days: 42,
      hours: 18,
      minutes: 35
    }
  end
end
