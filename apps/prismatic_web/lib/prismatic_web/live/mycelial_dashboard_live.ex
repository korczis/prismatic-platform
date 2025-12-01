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
  @spec mount(term(), term(), term()) :: term()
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
       all_events: [],
       paused: false,
       filter: "all",
       filter_orchestrator: "all",
       filter_event_type: "all"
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
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_pause", _params, socket) do
    {:noreply, assign(socket, paused: !socket.assigns.paused)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_metrics", _params, socket) do
    command_payload = %{
      "v" => 1,
      "t" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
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
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("force_pulse", _params, socket) do
    Coordinator.pulse()
    {:noreply, put_flash(socket, :info, "Pulse forced")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_events", _params, socket) do
    {:noreply, assign(socket, events: [], all_events: [])}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_filter", %{"filter" => filter}, socket) do
    {:noreply, socket |> assign(filter: filter) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_orchestrator_filter", %{"orchestrator" => orchestrator}, socket) do
    {:noreply, socket |> assign(filter_orchestrator: orchestrator) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_event_type_filter", %{"event_type" => event_type}, socket) do
    {:noreply, socket |> assign(filter_event_type: event_type) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_csv", _params, socket) do
    csv_content = export_events_to_csv(socket.assigns.events)

    {:noreply,
     socket
     |> push_event("download", %{
       filename: "mycelial_events_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.csv",
       content: csv_content,
       mimetype: "text/csv"
     })
     |> put_flash(:info, "Events exported to CSV")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_json", _params, socket) do
    json_content = export_events_to_json(socket.assigns.events)

    {:noreply,
     socket
     |> push_event("download", %{
       filename: "mycelial_events_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
       content: json_content,
       mimetype: "application/json"
     })
     |> put_flash(:info, "Events exported to JSON")}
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
       last_pulse: DateTime.truncate(DateTime.utc_now(), :second),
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
      orchestrator = extract_orchestrator(payload)
      event_type = extract_event(payload)

      event = %{
        type: :run,
        event: event_type,
        orchestrator: orchestrator,
        id: payload["run_id"],
        timestamp: payload["t"]
      }

      all_events = Enum.take([event | socket.assigns.all_events], @max_events)
      {:noreply, socket |> assign(all_events: all_events) |> apply_filters()}
    end
  end

  defp handle_step_event(_topic, payload, socket) do
    if socket.assigns.paused do
      {:noreply, socket}
    else
      orchestrator = extract_orchestrator(payload)
      event_type = extract_event(payload)

      event = %{
        type: :step,
        event: event_type,
        orchestrator: orchestrator,
        id: payload["step_id"],
        timestamp: payload["t"]
      }

      all_events = Enum.take([event | socket.assigns.all_events], @max_events)
      {:noreply, socket |> assign(all_events: all_events) |> apply_filters()}
    end
  end

  defp extract_event(payload), do: payload["data"]["event"] || "unknown"

  defp extract_orchestrator(payload) do
    payload
    |> get_in(["data", "orchestrator"])
    |> case do
      nil -> "unknown"
      orchestrator when is_binary(orchestrator) -> orchestrator
      orchestrator when is_atom(orchestrator) -> Atom.to_string(orchestrator)
      _ -> "unknown"
    end
  end

  defp apply_filters(socket) do
    filtered_events =
      socket.assigns.all_events
      |> filter_by_type(socket.assigns.filter)
      |> filter_by_orchestrator(socket.assigns.filter_orchestrator)
      |> filter_by_event_type(socket.assigns.filter_event_type)

    assign(socket, events: filtered_events)
  end

  defp filter_by_type(events, "all"), do: events
  defp filter_by_type(events, "run"), do: Enum.filter(events, &(&1.type == :run))
  defp filter_by_type(events, "step"), do: Enum.filter(events, &(&1.type == :step))
  defp filter_by_type(events, _), do: events

  defp filter_by_orchestrator(events, "all"), do: events
  defp filter_by_orchestrator(events, orchestrator), do: Enum.filter(events, &(&1.orchestrator == orchestrator))

  defp filter_by_event_type(events, "all"), do: events
  defp filter_by_event_type(events, event_type), do: Enum.filter(events, &(&1.event == event_type))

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
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div
      class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen"
      phx-hook="Download"
      id="mycelial-dashboard"
    >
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
      
    <!-- Main Metrics Grid -->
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
            {safe_round(@metrics.avg_latency_ms)}<span class="text-sm">ms</span>
          </div>
        </div>
      </div>
      
    <!-- Latency Percentiles Grid -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-gradient-to-br from-blue-50 to-blue-100 dark:from-blue-900 dark:to-blue-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-blue-700 dark:text-blue-300">Throughput</div>
            <svg
              class="w-5 h-5 text-blue-600 dark:text-blue-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
              >
              </path>
            </svg>
          </div>
          <div class="text-2xl font-bold text-blue-900 dark:text-blue-100">
            {@performance["ops_per_sec"]}<span class="text-sm ml-1">ops/s</span>
          </div>
        </div>

        <div class="bg-gradient-to-br from-green-50 to-green-100 dark:from-green-900 dark:to-green-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-green-700 dark:text-green-300">P50 Latency</div>
            <span class="text-xs px-2 py-1 bg-green-200 dark:bg-green-700 text-green-800 dark:text-green-100 rounded">
              median
            </span>
          </div>
          <div class="text-2xl font-bold text-green-900 dark:text-green-100">
            {safe_round(@performance["p50_latency_ms"])}<span class="text-sm ml-1">ms</span>
          </div>
        </div>

        <div class="bg-gradient-to-br from-yellow-50 to-yellow-100 dark:from-yellow-900 dark:to-yellow-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-yellow-700 dark:text-yellow-300">P95 Latency</div>
            <span class="text-xs px-2 py-1 bg-yellow-200 dark:bg-yellow-700 text-yellow-800 dark:text-yellow-100 rounded">
              95th
            </span>
          </div>
          <div class="text-2xl font-bold text-yellow-900 dark:text-yellow-100">
            {safe_round(@performance["p95_latency_ms"])}<span class="text-sm ml-1">ms</span>
          </div>
        </div>

        <div class="bg-gradient-to-br from-red-50 to-red-100 dark:from-red-900 dark:to-red-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-red-700 dark:text-red-300">P99 Latency</div>
            <span class="text-xs px-2 py-1 bg-red-200 dark:bg-red-700 text-red-800 dark:text-red-100 rounded">
              99th
            </span>
          </div>
          <div class="text-2xl font-bold text-red-900 dark:text-red-100">
            {safe_round(@performance["p99_latency_ms"])}<span class="text-sm ml-1">ms</span>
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
              {safe_round(@performance["p50_latency_ms"])}<span class="text-sm">ms</span>
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">P95 Latency</div>
            <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
              {safe_round(@performance["p95_latency_ms"])}<span class="text-sm">ms</span>
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400">P99 Latency</div>
            <div class="text-2xl font-bold text-orange-600 dark:text-orange-400">
              {safe_round(@performance["p99_latency_ms"])}<span class="text-sm">ms</span>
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
            Event Stream ({length(@events)} / {length(@all_events)} total)
          </h2>
          <div class="flex gap-2">
            <button
              phx-click="export_csv"
              class="px-3 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm flex items-center gap-1"
              title="Export filtered events to CSV"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                >
                </path>
              </svg>
              CSV
            </button>
            <button
              phx-click="export_json"
              class="px-3 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm flex items-center gap-1"
              title="Export filtered events to JSON"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                >
                </path>
              </svg>
              JSON
            </button>
            <button
              phx-click="toggle_pause"
              class={"px-3 py-2 rounded-lg text-sm #{if @paused, do: "bg-yellow-600 text-white", else: "bg-gray-200 dark:bg-gray-700 text-gray-900 dark:text-white"}"}
            >
              {if @paused, do: "Resume", else: "Pause"}
            </button>
            <button
              phx-click="clear_events"
              class="px-3 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg text-sm"
            >
              Clear
            </button>
          </div>
        </div>
        
    <!-- Enhanced Filters Grid -->
        <div class="grid grid-cols-1 md:grid-cols-3 gap-3 mb-4">
          <!-- Type Filter -->
          <div>
            <label class="block text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
              Event Type
            </label>
            <select
              phx-change="set_filter"
              name="filter"
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
            >
              <option value="all" selected={@filter == "all"}>All Types</option>
              <option value="run" selected={@filter == "run"}>Run Events</option>
              <option value="step" selected={@filter == "step"}>Step Events</option>
            </select>
          </div>
          
    <!-- Orchestrator Filter -->
          <div>
            <label class="block text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
              Orchestrator
            </label>
            <select
              phx-change="set_orchestrator_filter"
              name="orchestrator"
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
            >
              <option value="all" selected={@filter_orchestrator == "all"}>All Orchestrators</option>
              <%= for orch <- get_unique_orchestrators(@all_events) do %>
                <option value={orch} selected={@filter_orchestrator == orch}>{orch}</option>
              <% end %>
            </select>
          </div>
          
    <!-- Event Detail Filter -->
          <div>
            <label class="block text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
              Event Detail
            </label>
            <select
              phx-change="set_event_type_filter"
              name="event_type"
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
            >
              <option value="all" selected={@filter_event_type == "all"}>All Details</option>
              <%= for evt <- get_unique_event_types(@all_events) do %>
                <option value={evt} selected={@filter_event_type == evt}>{evt}</option>
              <% end %>
            </select>
          </div>
        </div>

        <div class="space-y-1 max-h-96 overflow-y-auto font-mono text-xs">
          <%= for event <- @events do %>
            <div class="p-2 rounded bg-gray-50 dark:bg-gray-700 flex items-center justify-between gap-2">
              <div class="flex items-center gap-2 flex-1">
                <span class="text-gray-500 text-[10px]">{format_time(event.timestamp)}</span>
                <span class={"font-semibold #{event_color(event)}"}>
                  {String.upcase(to_string(event.type))}:{String.upcase(event.event)}
                </span>
                <span class="text-xs px-2 py-0.5 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded">
                  {event.orchestrator}
                </span>
              </div>
              <span class="text-gray-700 dark:text-gray-300 text-[10px]">{event.id}</span>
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

  defp get_unique_orchestrators(events) do
    events
    |> Enum.map(&Map.get(&1, :orchestrator, "unknown"))
    |> Enum.uniq()
    |> Enum.filter(&(&1 != "unknown"))
    |> Enum.sort()
  rescue
    _ -> []
  end

  defp get_unique_event_types(events) do
    events
    |> Enum.map(&Map.get(&1, :event, "unknown"))
    |> Enum.uniq()
    |> Enum.filter(&(&1 != "unknown"))
    |> Enum.sort()
  rescue
    _ -> []
  end

  defp export_events_to_csv(events) do
    header = "Timestamp,Type,Event,Orchestrator,ID\n"

    rows =
      Enum.map_join(events, "\n", fn event ->
        Enum.map_join(
          [
            format_timestamp_for_export(Map.get(event, :timestamp)),
            to_string(Map.get(event, :type, "")),
            to_string(Map.get(event, :event, "")),
            to_string(Map.get(event, :orchestrator, "")),
            to_string(Map.get(event, :id, ""))
          ],
          ",",
          &escape_csv/1
        )
      end)

    header <> rows
  end

  defp export_events_to_json(events) do
    events
    |> Enum.map(fn event ->
      %{
        timestamp: Map.get(event, :timestamp),
        type: Map.get(event, :type),
        event: Map.get(event, :event),
        orchestrator: Map.get(event, :orchestrator),
        id: Map.get(event, :id)
      }
    end)
    |> Jason.encode!(pretty: true)
  rescue
    _ -> "[]"
  end

  defp escape_csv(value) when is_binary(value) do
    if String.contains?(value, [",", "\"", "\n"]) do
      "\"#{String.replace(value, "\"", "\"\"")}\""
    else
      value
    end
  end

  defp escape_csv(value), do: to_string(value)

  defp format_timestamp_for_export(nil), do: ""

  defp format_timestamp_for_export(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> DateTime.to_iso8601(dt)
      _ -> timestamp
    end
  end

  defp format_timestamp_for_export(_), do: ""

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

  defp safe_round(value) when is_number(value), do: round(value)

  defp safe_round(value) when is_binary(value) do
    case Float.parse(value) do
      {num, _} -> round(num)
      :error -> 0
    end
  end

  defp safe_round(_), do: 0
end
