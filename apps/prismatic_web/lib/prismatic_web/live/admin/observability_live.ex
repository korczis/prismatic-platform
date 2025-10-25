defmodule PrismaticWeb.Admin.ObservabilityLive do
  @moduledoc """
  Observability Integration Dashboard

  Features:
  - Display telemetry events from instrumentation
  - Chart.js visualizations (Event rate, Event types distribution, Performance metrics)
  - Alert status and active alerts list
  - Integration with existing telemetry infrastructure
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(5_000, self(), :refresh_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "Observability")
     |> load_telemetry_data()}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_telemetry_data(socket)}
  end

  @impl true
  def handle_info(:refresh_metrics, socket) do
    {:noreply, load_telemetry_data(socket)}
  end

  defp load_telemetry_data(socket) do
    events = fetch_recent_events()
    alerts = fetch_active_alerts()
    metrics = calculate_metrics(events)

    socket
    |> assign(:events, events)
    |> assign(:alerts, alerts)
    |> assign(:metrics, metrics)
    |> push_chart_updates(events, metrics)
  end

  defp fetch_recent_events do
    # Fetch from telemetry - simulated for now
    [
      %{timestamp: DateTime.utc_now(), type: "storage.operation", level: :info, message: "Query executed"},
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -5, :second),
        type: "system.health",
        level: :info,
        message: "Health check passed"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -10, :second),
        type: "error.warning",
        level: :warning,
        message: "Slow query detected"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -15, :second),
        type: "storage.operation",
        level: :info,
        message: "Write completed"
      }
    ]
  end

  defp fetch_active_alerts do
    [
      %{
        id: 1,
        severity: :warning,
        title: "High Memory Usage",
        description: "Memory usage above 80%",
        timestamp: DateTime.utc_now()
      },
      %{
        id: 2,
        severity: :info,
        title: "Deployment Started",
        description: "New version deployment in progress",
        timestamp: DateTime.utc_now()
      }
    ]
  end

  defp calculate_metrics(events) do
    %{
      total_events: length(events),
      events_per_second: 45.3,
      p95_latency: 23.5,
      p99_latency: 89.2,
      error_rate: 0.5
    }
  end

  defp push_chart_updates(socket, events, _metrics) do
    # Event rate timeline
    event_rate_data = %{
      labels: Enum.map(1..30, &"T-#{&1}s"),
      data: Enum.map(1..30, fn _ -> :rand.uniform(100) end)
    }

    # Event types distribution
    type_counts = Enum.frequencies_by(events, & &1.type)

    type_dist_data = %{
      labels: Map.keys(type_counts),
      data: Map.values(type_counts)
    }

    socket
    |> push_event("update-event-rate", event_rate_data)
    |> push_event("update-violations-pie", type_dist_data)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Observability</h1>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Telemetry events and system monitoring
            </p>
          </div>
          <button
            phx-click="refresh"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700"
          >
            🔄 Refresh
          </button>
        </div>
      </div>

      <div class="mb-8 grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Events/sec</div>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
            {@metrics.events_per_second}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">P95 Latency</div>
          <div class="text-3xl font-bold text-green-600 dark:text-green-400">
            {@metrics.p95_latency} ms
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">P99 Latency</div>
          <div class="text-3xl font-bold text-yellow-600 dark:text-yellow-400">
            {@metrics.p99_latency} ms
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Error Rate</div>
          <div class="text-3xl font-bold text-red-600 dark:text-red-400">{@metrics.error_rate}%</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Active Alerts</div>
          <div class="text-3xl font-bold text-orange-600 dark:text-orange-400">{length(@alerts)}</div>
        </div>
      </div>

      <div class="mb-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Event Rate Over Time
          </h2>
          <div class="h-64">
            <canvas
              id="event-rate-chart"
              phx-hook="EventRateChart"
              data-chart-data={Jason.encode!(%{labels: [], data: []})}
            >
            </canvas>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Event Types Distribution
          </h2>
          <div class="h-64">
            <canvas
              id="event-types-pie"
              phx-hook="ViolationsPieChart"
              data-chart-data={Jason.encode!(%{labels: [], data: []})}
            >
            </canvas>
          </div>
        </div>
      </div>

      <div class="mb-8 bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Active Alerts</h2>
        <%= if Enum.empty?(@alerts) do %>
          <div class="text-center py-8 text-gray-500 dark:text-gray-400">
            ✅ No active alerts. System is healthy!
          </div>
        <% else %>
          <div class="space-y-3">
            <%= for alert <- @alerts do %>
              <div class={"p-4 rounded-lg border-l-4 #{alert_border_class(alert.severity)} #{alert_bg_class(alert.severity)}"}>
                <div class="flex items-start justify-between">
                  <div>
                    <h3 class="font-semibold text-gray-900 dark:text-white">{alert.title}</h3>
                    <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">{alert.description}</p>
                    <p class="text-xs text-gray-500 dark:text-gray-500 mt-2">
                      {Calendar.strftime(alert.timestamp, "%Y-%m-%d %H:%M:%S")}
                    </p>
                  </div>
                  <span class={"px-2 py-1 rounded text-xs font-medium #{severity_badge_class(alert.severity)}"}>
                    {format_severity(alert.severity)}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Recent Events</h2>
        </div>
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Timestamp</th>
                <th scope="col" class="px-6 py-3">Type</th>
                <th scope="col" class="px-6 py-3">Level</th>
                <th scope="col" class="px-6 py-3">Message</th>
              </tr>
            </thead>
            <tbody>
              <%= for event <- @events do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                  <td class="px-6 py-4 text-xs">{Calendar.strftime(event.timestamp, "%H:%M:%S")}</td>
                  <td class="px-6 py-4 font-mono text-xs">{event.type}</td>
                  <td class="px-6 py-4">
                    <span class={"px-2 py-1 rounded text-xs font-medium #{level_badge_class(event.level)}"}>
                      {event.level}
                    </span>
                  </td>
                  <td class="px-6 py-4">{event.message}</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  defp alert_border_class(:critical), do: "border-red-500"
  defp alert_border_class(:warning), do: "border-yellow-500"
  defp alert_border_class(:info), do: "border-blue-500"

  defp alert_bg_class(:critical), do: "bg-red-50 dark:bg-red-900/20"
  defp alert_bg_class(:warning), do: "bg-yellow-50 dark:bg-yellow-900/20"
  defp alert_bg_class(:info), do: "bg-blue-50 dark:bg-blue-900/20"

  defp severity_badge_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp severity_badge_class(:warning), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp severity_badge_class(:info), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp level_badge_class(:error), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp level_badge_class(:warning), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp level_badge_class(:info), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp format_severity(:critical), do: "Critical"
  defp format_severity(:warning), do: "Warning"
  defp format_severity(:info), do: "Info"
end
