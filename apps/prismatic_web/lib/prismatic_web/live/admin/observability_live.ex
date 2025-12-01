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

  alias PrismaticWeb.Alerts.Engine
  alias PrismaticWeb.Metrics.Collector

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time metric updates
      Prismatic.PubSub.subscribe("observability_metrics")
      Prismatic.PubSub.subscribe("observability_alerts")

      :timer.send_interval(5_000, self(), :refresh_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "Observability")
     |> load_telemetry_data()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, load_telemetry_data(socket)}
  end

  @impl true
  def handle_info(:refresh_metrics, socket) do
    {:noreply, load_telemetry_data(socket)}
  end

  @impl true
  def handle_info({:metrics_update, _metrics}, socket) do
    # Real-time metrics update from PubSub
    {:noreply, load_telemetry_data(socket)}
  end

  @impl true
  def handle_info({:alert_triggered, _alert}, socket) do
    # Real-time alert notification from PubSub
    {:noreply, load_telemetry_data(socket)}
  end

  @impl true
  def handle_info({:alert_resolved, _alert}, socket) do
    # Real-time alert resolution from PubSub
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
    # Fetch real telemetry events from Collector's metric history
    all_metrics = Collector.get_all_metrics()

    # Extract events from latency, throughput, and error metrics
    latency_events =
      case all_metrics.latency do
        %{history: history} when is_list(history) ->
          Enum.map(history, fn {timestamp, duration} ->
            duration_rounded =
              if is_float(duration), do: Float.round(duration, 2), else: duration

            %{
              timestamp: timestamp,
              type: "performance.latency",
              level: if(duration > 2000, do: :warning, else: :info),
              message: "Request latency: #{duration_rounded}ms"
            }
          end)

        _ ->
          []
      end

    error_events =
      case all_metrics.errors do
        %{breakdown: breakdown} when is_list(breakdown) ->
          Enum.map(breakdown, fn {error_type, count} ->
            %{
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
              type: "error.#{error_type}",
              level: :error,
              message: "#{count} errors of type #{error_type}"
            }
          end)

        _ ->
          []
      end

    throughput_events = [
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        type: "performance.throughput",
        level: :info,
        message: "Current throughput: #{all_metrics.throughput.current} req/s"
      }
    ]

    # Combine and sort by timestamp (most recent first)
    (latency_events ++ error_events ++ throughput_events)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(20)
  end

  defp fetch_active_alerts do
    # Fetch real active alerts from the Alert Engine
    Enum.map(Engine.list_active_alerts(), fn alert ->
      %{
        id: alert.id,
        severity: alert.severity,
        title: alert.title,
        description: alert.description,
        timestamp: alert.triggered_at
      }
    end)
  end

  defp calculate_metrics(_events) do
    # Fetch real metrics from the Collector
    all_metrics = Collector.get_all_metrics()

    %{
      total_events: 0,
      # Use real values from Collector
      events_per_second: all_metrics.throughput.current,
      p95_latency: all_metrics.latency.p95,
      p99_latency: all_metrics.latency.p99,
      error_rate: all_metrics.errors.rate
    }
  end

  defp push_chart_updates(socket, events, _metrics) do
    # Fetch real throughput history for event rate chart
    all_metrics = Collector.get_all_metrics()

    event_rate_data =
      case all_metrics.throughput.history do
        history when is_list(history) and length(history) > 0 ->
          # Extract last 30 data points
          recent_history = Enum.take(history, -30)

          %{
            labels:
              Enum.map(recent_history, fn {timestamp, _count} ->
                Calendar.strftime(timestamp, "%H:%M:%S")
              end),
            data: Enum.map(recent_history, fn {_timestamp, count} -> count end)
          }

        _ ->
          # Fallback if no history available yet
          %{
            labels: Enum.map(1..30, &"T-#{&1}s"),
            data: List.duplicate(0, 30)
          }
      end

    # Event types distribution from real events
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
  @spec render(term()) :: term()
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
