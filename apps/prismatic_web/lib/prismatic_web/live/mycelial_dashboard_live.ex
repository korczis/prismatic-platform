defmodule PrismaticWeb.MycelialDashboardLive do
  @moduledoc """
  # Mycelial Dashboard - The Living Organism Visualization

  Real-time visualization of the mycelial runtime coordination system.
  Displays global heartbeat, active orchestrators, agent metrics, and system health.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Runtime.Coordinator
  alias Prismatic.Runtime.Topics

  require Logger

  @max_events 100

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())
      Enum.each(Topics.all_run_topics(), &Phoenix.PubSub.subscribe(Prismatic.PubSub, &1))
      Enum.each(Topics.all_step_topics(), &Phoenix.PubSub.subscribe(Prismatic.PubSub, &1))
    end

    {:ok,
     assign(socket,
       heartbeat: nil,
       last_pulse: nil,
       pulse_indicator: false,
       metrics: %{inflight: 0, ok: 0, failed: 0, timeout: 0, avg_latency_ms: 0},
       performance: %{"ops_per_sec" => 0, "p50_latency_ms" => 0, "p95_latency_ms" => 0, "p99_latency_ms" => 0},
       agents: %{},
       system: %{},
       health: :unknown,
       events: [],
       paused: false,
       filter: "all"
     )}
  end

  @impl true
  def handle_info({:prismatic, topic, payload}, socket) do
    cond do
      topic == Topics.heartbeat() ->
        handle_heartbeat(payload, socket)

      String.starts_with?(topic, "prismatic:run:") ->
        handle_run_event(topic, payload, socket)

      String.starts_with?(topic, "prismatic:step:") ->
        handle_step_event(topic, payload, socket)

      true ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("toggle_pause", _params, socket) do
    {:noreply, assign(socket, paused: !socket.assigns.paused)}
  end

  @impl true
  def handle_event("reset_metrics", _params, socket) do
    command_payload = %{
      "v" => 1,
      "t" => DateTime.to_iso8601(DateTime.utc_now()),
      "data" => %{"target" => "coordinator", "command" => "reset_metrics"}
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      Topics.commands(),
      {:prismatic, Topics.commands(), command_payload}
    )

    {:noreply, put_flash(socket, :info, "Metrics reset")}
  end

  @impl true
  def handle_event("force_pulse", _params, socket) do
    Coordinator.pulse()
    {:noreply, put_flash(socket, :info, "Pulse forced")}
  end

  @impl true
  def handle_event("clear_events", _params, socket) do
    {:noreply, assign(socket, events: [])}
  end

  @impl true
  def handle_event("set_filter", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, filter: filter)}
  end

  defp handle_heartbeat(payload, socket) do
    data = payload["data"] || %{}

    metrics = %{
      inflight: data["inflight"] || 0,
      ok: data["ok"] || 0,
      failed: data["failed"] || 0,
      timeout: data["timeout"] || 0,
      avg_latency_ms: data["avg_latency_ms"] || 0
    }

    performance =
      data["performance"] ||
        %{
          "ops_per_sec" => 0,
          "p50_latency_ms" => 0,
          "p95_latency_ms" => 0,
          "p99_latency_ms" => 0
        }

    {:noreply,
     assign(socket,
       heartbeat: payload,
       last_pulse: DateTime.utc_now(),
       pulse_indicator: !socket.assigns.pulse_indicator,
       metrics: metrics,
       performance: performance,
       agents: data["agents"] || %{},
       system: data["system"] || %{},
       health: calculate_health(metrics, data["system"] || %{})
     )}
  end

  defp handle_run_event(_topic, payload, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      event = %{
        type: :run,
        event: extract_event(payload),
        id: payload["run_id"],
        timestamp: payload["t"]
      }

      {:noreply, assign(socket, events: Enum.take([event | socket.assigns.events], @max_events))}
    end
  end

  defp handle_step_event(_topic, payload, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      event = %{
        type: :step,
        event: extract_event(payload),
        id: payload["step_id"],
        timestamp: payload["t"]
      }

      {:noreply, assign(socket, events: Enum.take([event | socket.assigns.events], @max_events))}
    end
  end

  defp extract_event(payload), do: payload["data"]["event"] || "unknown"

  defp calculate_health(metrics, _system) do
    failed_rate =
      if metrics.ok + metrics.failed > 0,
        do: metrics.failed / (metrics.ok + metrics.failed),
        else: 0

    cond do
      failed_rate > 0.2 -> :critical
      failed_rate > 0.1 -> :degraded
      metrics.avg_latency_ms > 5000 -> :degraded
      true -> :healthy
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <div class="mb-6 flex items-center justify-between">
        <div class="flex items-center gap-4">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Mycelial Dashboard</h1>
          <div class={"w-4 h-4 rounded-full #{if @pulse_indicator, do: "bg-green-500 animate-ping", else: "bg-green-500"}"}>
          </div>
          <span class={"px-3 py-1 rounded-full text-xs font-semibold #{health_class(@health)}"}>
            {@health}
          </span>
        </div>
        <div class="flex gap-2">
          <button
            phx-click="force_pulse"
            class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg"
          >
            Force Pulse
          </button>
          <button
            phx-click="reset_metrics"
            class="px-4 py-2 bg-yellow-600 hover:bg-yellow-700 text-white rounded-lg"
          >
            Reset
          </button>
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-5 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400">Inflight</div>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400 mt-2">
            {@metrics.inflight}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400">Success</div>
          <div class="text-3xl font-bold text-green-600 dark:text-green-400 mt-2">
            {@metrics.ok}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400">Failed</div>
          <div class="text-3xl font-bold text-red-600 dark:text-red-400 mt-2">
            {@metrics.failed}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400">Timeout</div>
          <div class="text-3xl font-bold text-orange-600 dark:text-orange-400 mt-2">
            {@metrics.timeout}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400">Avg Latency</div>
          <div class="text-3xl font-bold text-purple-600 dark:text-purple-400 mt-2">
            {round(@metrics.avg_latency_ms)}<span class="text-sm">ms</span>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
        <h2 class="text-xl font-bold mb-4 text-gray-900 dark:text-white">Performance Metrics</h2>
        <div class="grid grid-cols-4 gap-4 mb-6">
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Throughput</div>
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@performance["ops_per_sec"]} <span class="text-sm">ops/s</span>
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">P50 Latency</div>
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {round(@performance["p50_latency_ms"])}<span class="text-sm">ms</span>
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">P95 Latency</div>
            <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
              {round(@performance["p95_latency_ms"])}<span class="text-sm">ms</span>
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">P99 Latency</div>
            <div class="text-2xl font-bold text-orange-600 dark:text-orange-400">
              {round(@performance["p99_latency_ms"])}<span class="text-sm">ms</span>
            </div>
          </div>
        </div>

        <h2 class="text-xl font-bold mb-4 text-gray-900 dark:text-white">System Metrics</h2>
        <div class="grid grid-cols-4 gap-4">
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Uptime</div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {format_uptime(@system["uptime_seconds"] || 0)}
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Memory</div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {Float.round(@system["memory_mb"] || 0, 1)} MB
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">CPU</div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {Float.round(@system["cpu_percent"] || 0, 1)}%
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Processes</div>
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {@system["process_count"] || 0}
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-xl font-bold text-gray-900 dark:text-white">
            Event Stream ({length(@events)})
          </h2>
          <div class="flex gap-2">
            <select
              phx-change="set_filter"
              name="filter"
              class="px-3 py-2 border rounded-lg text-sm bg-white dark:bg-gray-700"
            >
              <option value="all">All Events</option>
              <option value="run">Run Events</option>
              <option value="step">Step Events</option>
            </select>
            <button
              phx-click="toggle_pause"
              class={"px-3 py-2 rounded-lg text-sm #{if @paused, do: "bg-yellow-600 text-white", else: "bg-gray-200 dark:bg-gray-700"}"}
            >
              {if @paused, do: "Resume", else: "Pause"}
            </button>
            <button
              phx-click="clear_events"
              class="px-3 py-2 bg-red-600 text-white rounded-lg text-sm"
            >
              Clear
            </button>
          </div>
        </div>

        <div class="space-y-1 max-h-96 overflow-y-auto font-mono text-xs">
          <%= for event <- @events do %>
            <div class="p-2 rounded bg-gray-50 dark:bg-gray-700">
              <span class="text-gray-500">{format_time(event.timestamp)}</span>
              <span class={"font-semibold #{event_color(event)}"}>
                {String.upcase(to_string(event.type))}:{String.upcase(event.event)}
              </span>
              <span class="text-gray-700 dark:text-gray-300">{event.id}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp health_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp health_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp health_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp health_class(_), do: "bg-gray-100 text-gray-800"

  defp event_color(%{event: "failed"}), do: "text-red-600"
  defp event_color(%{event: "timeout"}), do: "text-orange-600"
  defp event_color(%{event: "started"}), do: "text-blue-600"
  defp event_color(%{event: "finished"}), do: "text-green-600"
  defp event_color(_), do: "text-gray-600"

  defp format_time(iso8601) when is_binary(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _} -> Calendar.strftime(dt, "%H:%M:%S")
      _ -> iso8601
    end
  end

  defp format_time(_), do: ""

  defp format_uptime(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_uptime(_), do: "0h 0m"
end
