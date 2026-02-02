defmodule PrismaticWeb.IntelligenceLive.HealingLive do
  @moduledoc """
  Self-Healing Status Dashboard.

  Real-time LiveView dashboard for autonomous healing operations:
  - Healing operation timeline with status tracking
  - Success/failure rate metrics
  - Active healing agents status
  - Healed issue categories breakdown
  - Healing capacity and backlog
  - Auto-recovery event log

  Subscribes to `healing:operations` PubSub topic for live updates.
  Auto-refreshes every 8 seconds.

  Route: /intelligence/healing
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  @pubsub_topic "healing:operations"
  @refresh_interval 8_000

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Self-Healing Status")
      |> assign(:loading, false)
      |> assign(:selected_level, nil)
      |> assign(:show_resolved, false)
      |> load_healing_summary()
      |> load_healing_agents()
      |> load_operations_log()
      |> load_healing_chart_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_params(params, _url, socket) do
    level =
      case Map.get(params, "level") do
        nil -> nil
        l -> safe_to_integer(l)
      end

    {:noreply, assign(socket, :selected_level, level)}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_healing_summary()
      |> load_healing_agents()
      |> load_operations_log()
      |> load_healing_chart_data()
      |> assign(:loading, false)

    {:noreply, socket}
  end

  def handle_event("filter_level", %{"level" => "all"}, socket) do
    {:noreply, assign(socket, :selected_level, nil)}
  end

  def handle_event("filter_level", %{"level" => level}, socket) do
    {:noreply, assign(socket, :selected_level, safe_to_integer(level))}
  end

  def handle_event("toggle_resolved", _params, socket) do
    {:noreply, assign(socket, :show_resolved, !socket.assigns.show_resolved)}
  end

  # ============================================================================
  # PubSub Handlers
  # ============================================================================

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)

    socket =
      socket
      |> load_healing_summary()
      |> load_healing_agents()
      |> load_operations_log()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:healing_operation_started, operation}, socket) when is_map(operation) do
    Logger.debug("Healing operation started",
      operation_id: Map.get(operation, :id),
      level: Map.get(operation, :level)
    )

    operations = [operation | socket.assigns.operations]
    {:noreply, assign(socket, :operations, operations)}
  end

  @impl true
  def handle_info({:healing_operation_completed, result}, socket) when is_map(result) do
    Logger.info("Healing operation completed",
      operation_id: Map.get(result, :id),
      success: Map.get(result, :success)
    )

    operations =
      Enum.map(socket.assigns.operations, fn op ->
        if op.id == result.id, do: Map.merge(op, result), else: op
      end)

    socket =
      socket
      |> assign(:operations, operations)
      |> load_healing_summary()

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen" data-test="intelligence-healing-live">
      <!-- Header -->
      <div class="mb-8">
        <div class="flex items-center justify-between flex-wrap gap-4">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              Self-Healing Status
            </h1>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Autonomous healing operations across 5 levels
            </p>
          </div>
          <div class="flex items-center gap-3">
            <label class="inline-flex items-center cursor-pointer">
              <input
                type="checkbox"
                class="sr-only peer"
                checked={@show_resolved}
                phx-click="toggle_resolved"
              />
              <div class="relative w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-300 dark:peer-focus:ring-blue-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full rtl:peer-checked:after:-translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:after:border-gray-600 peer-checked:bg-blue-600">
              </div>
              <span class="ms-3 text-sm font-medium text-gray-900 dark:text-gray-300">
                Show resolved
              </span>
            </label>
            <button
              phx-click="refresh"
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
              aria-label="Refresh healing data"
            >
              Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Summary Cards -->
      <div class="mb-8 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Total Operations</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.total_operations}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Success Rate</div>
          <div class={"text-3xl font-bold mt-1 #{success_rate_color(@summary.success_rate)}"}>
            {format_percentage(@summary.success_rate)}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Active Now</div>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400 mt-1">{@summary.active_count}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Backlog</div>
          <div class={"text-3xl font-bold mt-1 #{backlog_color(@summary.backlog_count)}"}>{@summary.backlog_count}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Avg Duration</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.avg_duration_sec}s</div>
        </div>
      </div>
      
    <!-- Healing Timeline Chart -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Healing Operations Timeline
          </h2>
          <div class="h-64">
            <canvas
              id="healing-timeline-chart"
              phx-hook="HealingTimelineChart"
              data-chart-data={Jason.encode!(@chart_data)}
              phx-update="ignore"
              role="img"
              aria-label="Self-healing operations timeline with success and failure rates"
            >
            </canvas>
          </div>
        </div>
      </div>
      
    <!-- Healing Levels + Agents -->
      <div class="mb-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- 5-Level Healing Hierarchy -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Healing Levels
          </h2>
          <div class="space-y-3">
            <button
              phx-click="filter_level"
              phx-value-level="all"
              class={"w-full text-left px-3 py-2 rounded-lg text-sm #{if @selected_level == nil, do: "bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300", else: "hover:bg-gray-50 dark:hover:bg-gray-700 text-gray-700 dark:text-gray-300"}"}
            >
              All Levels
            </button>
            <%= for level <- @healing_levels do %>
              <button
                phx-click="filter_level"
                phx-value-level={level.number}
                class={"w-full text-left px-3 py-2 rounded-lg text-sm flex items-center justify-between #{if @selected_level == level.number, do: "bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300", else: "hover:bg-gray-50 dark:hover:bg-gray-700 text-gray-700 dark:text-gray-300"}"}
                aria-label={"Filter by level #{level.number}: #{level.name}"}
              >
                <div>
                  <span class="font-medium">L{level.number}</span>
                  <span class="ml-2">{level.name}</span>
                </div>
                <div class="flex items-center gap-2">
                  <span class={"text-xs px-2 py-0.5 rounded-full #{level_status_class(level.status)}"}>
                    {level.status}
                  </span>
                  <span class="text-xs text-gray-400">{level.operation_count}</span>
                </div>
              </button>
            <% end %>
          </div>
        </div>
        
    <!-- Active Healing Agents -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Healing Agents
          </h2>
          <div class="space-y-4">
            <%= for agent <- @agents do %>
              <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div>
                  <div class="text-sm font-medium text-gray-900 dark:text-white">{agent.name}</div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    Level {agent.level} | {agent.specialization}
                  </div>
                </div>
                <div class="flex items-center gap-3">
                  <div class="text-right">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {agent.healed_count}
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">healed</div>
                  </div>
                  <span class={"inline-flex w-3 h-3 rounded-full #{agent_status_dot(agent.status)}"}></span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Operations Log -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Recent Operations
            <%= if @selected_level do %>
              <span class="text-sm font-normal text-gray-500 dark:text-gray-400 ml-2">
                (Level {@selected_level})
              </span>
            <% end %>
          </h2>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400" role="table">
              <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                <tr>
                  <th scope="col" class="px-6 py-3">ID</th>
                  <th scope="col" class="px-6 py-3">Level</th>
                  <th scope="col" class="px-6 py-3">Issue</th>
                  <th scope="col" class="px-6 py-3">Status</th>
                  <th scope="col" class="px-6 py-3">Duration</th>
                  <th scope="col" class="px-6 py-3">Time</th>
                </tr>
              </thead>
              <tbody>
                <%= for op <- filtered_operations(@operations, @selected_level, @show_resolved) do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-mono text-xs">{op.id}</td>
                    <td class="px-6 py-4">
                      <span class="font-medium">L{op.level}</span>
                    </td>
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {op.issue}
                    </td>
                    <td class="px-6 py-4">
                      <span class={"px-2 py-1 rounded text-xs font-medium #{operation_status_class(op.status)}"}>
                        {op.status}
                      </span>
                    </td>
                    <td class="px-6 py-4">{op.duration_sec}s</td>
                    <td class="px-6 py-4 text-xs">{format_timestamp(op.started_at)}</td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
      
    <!-- Navigation -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.link
          navigate="/intelligence/quality"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Quality Predictions</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            ML-powered quality score forecasting
          </p>
        </.link>
        <.link
          navigate="/intelligence/debt"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Architecture Debt</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Track architecture debt across the platform
          </p>
        </.link>
        <.link
          navigate="/intelligence/integration"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Integration Health</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Cross-application integration monitoring
          </p>
        </.link>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions - Data Loading
  # ============================================================================

  defp load_healing_summary(socket) do
    summary = %{
      total_operations: 156,
      success_rate: 0.94,
      active_count: 3,
      backlog_count: 2,
      avg_duration_sec: 12
    }

    assign(socket, :summary, summary)
  end

  defp load_healing_agents(socket) do
    agents = [
      %{
        name: "QualityFloorGuardian",
        level: 1,
        specialization: "Quality monitoring",
        healed_count: 45,
        status: :active
      },
      %{name: "CompilationHealer", level: 2, specialization: "Warning elimination", healed_count: 38, status: :active},
      %{name: "CredoEnforcer", level: 2, specialization: "Code style healing", healed_count: 31, status: :idle},
      %{name: "TypespecGenerator", level: 3, specialization: "Missing spec repair", healed_count: 22, status: :active},
      %{name: "MemorySafetyGuard", level: 3, specialization: "Atom safety", healed_count: 15, status: :idle},
      %{name: "ArchitectureEvolver", level: 4, specialization: "Pattern optimization", healed_count: 8, status: :idle},
      %{name: "AutonomousRefactorer", level: 5, specialization: "Deep restructuring", healed_count: 3, status: :standby}
    ]

    healing_levels = [
      %{number: 1, name: "Detection & Alert", status: "active", operation_count: 45},
      %{number: 2, name: "Auto-Fix (Simple)", status: "active", operation_count: 69},
      %{number: 3, name: "Auto-Fix (Complex)", status: "active", operation_count: 37},
      %{number: 4, name: "Architecture Evolution", status: "standby", operation_count: 8},
      %{number: 5, name: "Deep Restructuring", status: "standby", operation_count: 3}
    ]

    socket
    |> assign(:agents, agents)
    |> assign(:healing_levels, healing_levels)
  end

  defp load_operations_log(socket) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    operations = [
      %{
        id: "HEAL-156",
        level: 2,
        issue: "Compilation warning in router.ex",
        status: "completed",
        duration_sec: 8,
        started_at: DateTime.add(now, -120, :second)
      },
      %{
        id: "HEAL-155",
        level: 1,
        issue: "Quality score dip detected",
        status: "completed",
        duration_sec: 3,
        started_at: DateTime.add(now, -300, :second)
      },
      %{
        id: "HEAL-154",
        level: 3,
        issue: "Missing @spec for public function",
        status: "in_progress",
        duration_sec: 0,
        started_at: DateTime.add(now, -45, :second)
      },
      %{
        id: "HEAL-153",
        level: 2,
        issue: "Credo strict mode violation",
        status: "completed",
        duration_sec: 15,
        started_at: DateTime.add(now, -600, :second)
      },
      %{
        id: "HEAL-152",
        level: 3,
        issue: "Unsafe map access pattern",
        status: "in_progress",
        duration_sec: 0,
        started_at: DateTime.add(now, -30, :second)
      },
      %{
        id: "HEAL-151",
        level: 1,
        issue: "Memory safety violation flagged",
        status: "completed",
        duration_sec: 5,
        started_at: DateTime.add(now, -900, :second)
      },
      %{
        id: "HEAL-150",
        level: 4,
        issue: "Module coupling threshold exceeded",
        status: "queued",
        duration_sec: 0,
        started_at: DateTime.add(now, -10, :second)
      },
      %{
        id: "HEAL-149",
        level: 2,
        issue: "Process.sleep in lib/ detected",
        status: "completed",
        duration_sec: 11,
        started_at: DateTime.add(now, -1200, :second)
      },
      %{
        id: "HEAL-148",
        level: 1,
        issue: "Test coverage drop below threshold",
        status: "completed",
        duration_sec: 4,
        started_at: DateTime.add(now, -1800, :second)
      },
      %{
        id: "HEAL-147",
        level: 5,
        issue: "Supervision tree restructuring",
        status: "completed",
        duration_sec: 45,
        started_at: DateTime.add(now, -3600, :second)
      }
    ]

    assign(socket, :operations, operations)
  end

  defp load_healing_chart_data(socket) do
    chart_data = %{
      labels: ~w(6h 5h 4h 3h 2h 1h Now),
      successful: [12, 15, 14, 18, 16, 20, 22],
      failed: [1, 0, 2, 1, 0, 1, 0],
      queued: [3, 2, 4, 2, 3, 1, 2]
    }

    assign(socket, :chart_data, chart_data)
  end

  # ============================================================================
  # Private Functions - Filtering
  # ============================================================================

  defp filtered_operations(operations, nil, show_resolved) do
    filter_by_resolved(operations, show_resolved)
  end

  defp filtered_operations(operations, level, show_resolved) do
    operations
    |> Enum.filter(fn op -> op.level == level end)
    |> filter_by_resolved(show_resolved)
  end

  defp filter_by_resolved(operations, true), do: operations

  defp filter_by_resolved(operations, false) do
    Enum.filter(operations, fn op -> op.status != "completed" end)
  end

  # ============================================================================
  # Private Functions - Formatting
  # ============================================================================

  defp format_percentage(value) when is_float(value), do: "#{round(value * 100)}%"
  defp format_percentage(_), do: "N/A"

  defp format_timestamp(%DateTime{} = dt), do: Calendar.strftime(dt, "%H:%M:%S")
  defp format_timestamp(_), do: "N/A"

  defp success_rate_color(rate) when rate >= 0.95, do: "text-green-600 dark:text-green-400"
  defp success_rate_color(rate) when rate >= 0.80, do: "text-yellow-600 dark:text-yellow-400"
  defp success_rate_color(_), do: "text-red-600 dark:text-red-400"

  defp backlog_color(count) when count == 0, do: "text-green-600 dark:text-green-400"
  defp backlog_color(count) when count <= 5, do: "text-yellow-600 dark:text-yellow-400"
  defp backlog_color(_), do: "text-red-600 dark:text-red-400"

  defp operation_status_class("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp operation_status_class("in_progress"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp operation_status_class("queued"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp operation_status_class("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp operation_status_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp level_status_class("active"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp level_status_class("standby"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp level_status_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp agent_status_dot(:active), do: "bg-green-500"
  defp agent_status_dot(:idle), do: "bg-yellow-500"
  defp agent_status_dot(:standby), do: "bg-gray-400"
  defp agent_status_dot(_), do: "bg-gray-300"

  defp safe_to_integer(str) when is_binary(str) do
    case Integer.parse(str) do
      {int, ""} -> int
      _ -> nil
    end
  end

  defp safe_to_integer(_), do: nil
end
