# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.LivingIntelligenceLive do
  @moduledoc """
  # Living Intelligence Dashboard

  Real-time visualization and control interface for the Living Mycelial Intelligence system.
  Provides action buttons for executing intelligence operations, real-time metrics,
  and consciousness state monitoring.

  ## Features

  - Execute living intelligence actions (analyze, evolve, coordinate, transform, verify)
  - Run complete living cycles
  - Monitor consciousness level and fitness score
  - View subsystem health and activity
  - Toggle continuous evolution mode
  - Real-time stats and execution history
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Mycelium.Living.LivingIntelligence
  alias PrismaticWeb.Components.UnifiedTable

  require Logger

  @refresh_interval 5_000
  @max_history 50

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :refresh_state, @refresh_interval)
    end

    initial_state = fetch_intelligence_state()

    socket =
      socket
      |> assign(
        UnifiedTable.unified_seo(
          page_title: "Living Intelligence — Consciousness Monitor",
          description:
            "Real-time consciousness level, fitness score, evolution generation, subsystem health for the Living Mycelial Intelligence system.",
          image: "/images/og/living-intelligence.png",
          type: "website",
          current_url: PrismaticWeb.Endpoint.url() <> "/mycelial/living"
        )
      )
      |> assign(:current_page, :mycelial_living)
      |> assign(
        state: initial_state,
        consciousness_level: Map.get(initial_state, :consciousness_level, 0.5),
        fitness_score: Map.get(initial_state, :fitness_score, 0.5),
        evolution_generation: Map.get(initial_state, :evolution_generation, 0),
        continuous_mode: Map.get(initial_state, :continuous_mode, false),
        subsystems: normalize_subsystems(Map.get(initial_state, :active_subsystems)),
        stats: Map.get(initial_state, :stats, %{}),
        execution_history: [],
        last_execution: nil,
        executing: false,
        error: nil
      )

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh_state, socket) do
    Process.send_after(self(), :refresh_state, @refresh_interval)

    state = fetch_intelligence_state()

    {:noreply,
     assign(socket,
       state: state,
       consciousness_level: state[:consciousness_level] || socket.assigns.consciousness_level,
       fitness_score: state[:fitness_score] || socket.assigns.fitness_score,
       evolution_generation: state[:evolution_generation] || socket.assigns.evolution_generation,
       continuous_mode: state[:continuous_mode] || socket.assigns.continuous_mode,
       subsystems: normalize_subsystems(Map.get(state, :active_subsystems)) || socket.assigns.subsystems,
       stats: state[:stats] || socket.assigns.stats
     )}
  end

  # Normalize subsystems to always be a map for consistent rendering
  defp normalize_subsystems(nil), do: %{}
  defp normalize_subsystems(subsystems) when is_map(subsystems), do: subsystems

  defp normalize_subsystems(subsystems) when is_list(subsystems) do
    Map.new(subsystems, fn
      {name, status} -> {name, status}
      name when is_atom(name) -> {name, :available}
      name when is_binary(name) -> {String.to_existing_atom(name), :available}
    end)
  end

  defp normalize_subsystems(_), do: %{}

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_action", %{"action" => action}, socket) do
    action_atom = String.to_existing_atom(action)

    {:noreply,
     socket
     |> assign(executing: true, error: nil)
     |> start_async(:execute_action, fn -> execute_action(action_atom) end)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_living_cycle", _params, socket) do
    {:noreply,
     socket
     |> assign(executing: true, error: nil)
     |> start_async(:run_cycle, fn -> run_living_cycle() end)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_continuous", _params, socket) do
    new_mode = !socket.assigns.continuous_mode

    if new_mode do
      LivingIntelligence.enable_continuous_mode()
    else
      LivingIntelligence.disable_continuous_mode()
    end

    {:noreply,
     socket
     |> assign(continuous_mode: new_mode)
     |> put_flash(:info, if(new_mode, do: "Continuous mode enabled", else: "Continuous mode disabled"))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_history", _params, socket) do
    {:noreply, assign(socket, execution_history: [])}
  end

  @impl true
  def handle_async(:execute_action, {:ok, result}, socket) do
    history_entry = %{
      type: :action,
      action: Map.get(result, :action),
      status: Map.get(result, :status),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      consciousness_level: result[:consciousness_state][:consciousness_level]
    }

    updated_history = Enum.take([history_entry | socket.assigns.execution_history], @max_history)

    {:noreply,
     socket
     |> assign(
       executing: false,
       last_execution: result,
       execution_history: updated_history,
       consciousness_level: result[:consciousness_state][:consciousness_level] || socket.assigns.consciousness_level,
       fitness_score: result[:consciousness_state][:fitness_score] || socket.assigns.fitness_score
     )
     |> put_flash(:info, "Action '#{result[:action]}' completed: #{result[:status]}")}
  end

  @impl true
  def handle_async(:execute_action, {:exit, reason}, socket) do
    Logger.error("[LivingIntelligenceLive] Action execution failed: #{inspect(reason)}")

    {:noreply,
     socket
     |> assign(executing: false, error: inspect(reason))
     |> put_flash(:error, "Action failed: #{inspect(reason)}")}
  end

  @impl true
  def handle_async(:run_cycle, {:ok, result}, socket) do
    history_entry = %{
      type: :cycle,
      action: :living_cycle,
      status: :completed,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      consciousness_level: Map.get(result, :consciousness_level),
      fitness_score: Map.get(result, :fitness_score)
    }

    updated_history = Enum.take([history_entry | socket.assigns.execution_history], @max_history)

    {:noreply,
     socket
     |> assign(
       executing: false,
       last_execution: result,
       execution_history: updated_history,
       consciousness_level: result[:consciousness_level] || socket.assigns.consciousness_level,
       fitness_score: result[:fitness_score] || socket.assigns.fitness_score,
       evolution_generation: result[:evolution_generation] || socket.assigns.evolution_generation
     )
     |> put_flash(
       :info,
       "Living cycle completed - Consciousness: #{Float.round(result[:consciousness_level] || 0.5, 3)}"
     )}
  end

  @impl true
  def handle_async(:run_cycle, {:exit, reason}, socket) do
    Logger.error("[LivingIntelligenceLive] Living cycle failed: #{inspect(reason)}")

    {:noreply,
     socket
     |> assign(executing: false, error: inspect(reason))
     |> put_flash(:error, "Living cycle failed: #{inspect(reason)}")}
  end

  defp fetch_intelligence_state do
    LivingIntelligence.get_consciousness_state()
  rescue
    _ -> %{}
  catch
    :exit, _ -> %{}
  end

  defp execute_action(action) do
    case LivingIntelligence.execute(action) do
      {:ok, result} -> result
      {:error, reason} -> raise "Action failed: #{inspect(reason)}"
    end
  end

  defp run_living_cycle do
    case LivingIntelligence.run_living_cycle() do
      {:ok, result} -> result
      {:error, reason} -> raise "Living cycle failed: #{inspect(reason)}"
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div class="flex items-center gap-4">
          <h1 class="text-3xl font-bold text-white">Living Intelligence</h1>
          <span class={"px-3 py-1 rounded-full text-xs font-semibold #{consciousness_class(@consciousness_level)}"}>
            Consciousness: {Float.round(@consciousness_level, 3)}
          </span>
          <span class={"px-3 py-1 rounded-full text-xs font-semibold #{if @continuous_mode, do: "bg-green-500/20 text-green-300", else: "bg-gray-500/20 text-gray-400"}"}>
            {if @continuous_mode, do: "Continuous", else: "Manual"}
          </span>
        </div>
        <div class="flex gap-2">
          <button
            phx-click="toggle_continuous"
            class={"px-4 py-2 rounded-lg text-white #{if @continuous_mode, do: "bg-orange-600 hover:bg-orange-700", else: "bg-green-600 hover:bg-green-700"}"}
          >
            {if @continuous_mode, do: "Disable Continuous", else: "Enable Continuous"}
          </button>
        </div>
      </div>
      
    <!-- Main Metrics Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
        <div class="bg-gradient-to-br from-purple-900 to-purple-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-purple-300">Consciousness Level</div>
            <svg class="w-5 h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
              >
              </path>
            </svg>
          </div>
          <div class="text-3xl font-bold text-purple-300">
            {Float.round(@consciousness_level * 100, 1)}<span class="text-sm ml-1">%</span>
          </div>
          <div class="mt-2 h-2 bg-purple-700 rounded-full">
            <div
              class="h-full bg-purple-400 rounded-full transition-all duration-500"
              style={"width: #{@consciousness_level * 100}%"}
            >
            </div>
          </div>
        </div>

        <div class="bg-gradient-to-br from-blue-900 to-blue-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-blue-300">Fitness Score</div>
            <svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6">
              </path>
            </svg>
          </div>
          <div class="text-3xl font-bold text-blue-300">
            {Float.round(@fitness_score * 100, 1)}<span class="text-sm ml-1">%</span>
          </div>
          <div class="mt-2 h-2 bg-blue-700 rounded-full">
            <div
              class="h-full bg-blue-400 rounded-full transition-all duration-500"
              style={"width: #{@fitness_score * 100}%"}
            >
            </div>
          </div>
        </div>

        <div class="bg-gradient-to-br from-green-900 to-green-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-green-300">Evolution Generation</div>
            <svg class="w-5 h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              >
              </path>
            </svg>
          </div>
          <div class="text-3xl font-bold text-green-300">
            Gen {@evolution_generation}
          </div>
        </div>

        <div class="bg-gradient-to-br from-yellow-900 to-yellow-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <div class="text-sm font-semibold text-yellow-300">Active Subsystems</div>
            <svg class="w-5 h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M19.428 15.428a2 2 0 00-1.022-.547l-2.387-.477a6 6 0 00-3.86.517l-.318.158a6 6 0 01-3.86.517L6.05 15.21a2 2 0 00-1.806.547M8 4h8l-1 1v5.172a2 2 0 00.586 1.414l5 5c1.26 1.26.367 3.414-1.415 3.414H4.828c-1.782 0-2.674-2.154-1.414-3.414l5-5A2 2 0 009 10.172V5L8 4z"
              >
              </path>
            </svg>
          </div>
          <div class="text-3xl font-bold text-yellow-300">
            {map_size(@subsystems)}
          </div>
        </div>
      </div>
      
    <!-- Action Buttons -->
      <div class="bg-white/5 rounded-lg shadow p-6 mb-6">
        <h2 class="text-xl font-bold text-white mb-4">Execute Actions</h2>
        <div class="grid grid-cols-2 lg:grid-cols-6 gap-3">
          <button
            phx-click="execute_action"
            phx-value-action="analyze"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-indigo-600 hover:bg-indigo-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                >
                </path>
              </svg>
              <span>Analyze</span>
            </div>
          </button>

          <button
            phx-click="execute_action"
            phx-value-action="evolve"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-green-600 hover:bg-green-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                >
                </path>
              </svg>
              <span>Evolve</span>
            </div>
          </button>

          <button
            phx-click="execute_action"
            phx-value-action="coordinate"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-blue-600 hover:bg-blue-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                >
                </path>
              </svg>
              <span>Coordinate</span>
            </div>
          </button>

          <button
            phx-click="execute_action"
            phx-value-action="transform"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-yellow-600 hover:bg-yellow-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                >
                </path>
              </svg>
              <span>Transform</span>
            </div>
          </button>

          <button
            phx-click="execute_action"
            phx-value-action="verify"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-purple-600 hover:bg-purple-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                >
                </path>
              </svg>
              <span>Verify</span>
            </div>
          </button>

          <button
            phx-click="run_living_cycle"
            disabled={@executing}
            class={"px-4 py-3 rounded-lg text-white font-semibold transition-all #{if @executing, do: "bg-gray-600 cursor-not-allowed", else: "bg-gradient-to-r from-purple-600 to-blue-600 hover:from-purple-700 hover:to-blue-700"}"}
          >
            <div class="flex flex-col items-center gap-1">
              <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 110-4m0 4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 110-4m0 4v2m0-6V4"
                >
                </path>
              </svg>
              <span>Living Cycle</span>
            </div>
          </button>
        </div>

        <%= if @executing do %>
          <div class="mt-4 flex items-center justify-center gap-2 text-blue-400">
            <svg class="animate-spin h-5 w-5" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            <span>Executing...</span>
          </div>
        <% end %>
      </div>
      
    <!-- Stats Grid -->
      <div class="grid grid-cols-2 lg:grid-cols-6 gap-4 mb-6">
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Executions</div>
          <div class="text-2xl font-bold text-white">{@stats[:executions] || 0}</div>
        </div>
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Living Cycles</div>
          <div class="text-2xl font-bold text-white">{@stats[:living_cycles] || 0}</div>
        </div>
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Evolutions</div>
          <div class="text-2xl font-bold text-white">{@stats[:evolutions_triggered] || 0}</div>
        </div>
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Swarms Coordinated</div>
          <div class="text-2xl font-bold text-white">{@stats[:swarms_coordinated] || 0}</div>
        </div>
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Verifications</div>
          <div class="text-2xl font-bold text-white">{@stats[:verifications_performed] || 0}</div>
        </div>
        <div class="bg-white/5 rounded-lg shadow p-4">
          <div class="text-xs text-gray-400">Consciousness Peaks</div>
          <div class="text-2xl font-bold text-white">{@stats[:consciousness_peaks] || 0}</div>
        </div>
      </div>
      
    <!-- Subsystems Status -->
      <div class="bg-white/5 rounded-lg shadow p-6 mb-6">
        <h2 class="text-xl font-bold text-white mb-4">Subsystems Status</h2>
        <div class="grid grid-cols-2 lg:grid-cols-5 gap-3">
          <%= for {name, status} <- @subsystems do %>
            <div class={"p-3 rounded-lg #{subsystem_class(status)}"}>
              <div class="text-sm font-semibold">{humanize_subsystem(name)}</div>
              <div class="text-xs mt-1">{subsystem_status_text(status)}</div>
            </div>
          <% end %>
          <%= if map_size(@subsystems) == 0 do %>
            <div class="col-span-full text-center text-gray-400 py-4">
              No subsystems available. Start the Living Intelligence supervisor.
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Execution History -->
      <div class="bg-white/5 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-xl font-bold text-white">Execution History</h2>
          <button
            phx-click="clear_history"
            class="px-3 py-1 bg-red-600 hover:bg-red-700 text-white rounded text-sm"
          >
            Clear
          </button>
        </div>
        <div class="space-y-2 max-h-64 overflow-y-auto">
          <%= for entry <- @execution_history do %>
            <div class="p-2 rounded bg-white/5 flex items-center justify-between gap-2">
              <div class="flex items-center gap-2">
                <span class={"px-2 py-0.5 rounded text-xs font-semibold #{history_type_class(entry.type)}"}>
                  {String.upcase(to_string(entry.type))}
                </span>
                <span class="text-white font-medium">{entry.action}</span>
                <span class={"px-2 py-0.5 rounded text-xs #{history_status_class(entry.status)}"}>
                  {entry.status}
                </span>
              </div>
              <div class="flex items-center gap-2">
                <%= if Map.get(entry, :consciousness_level) do %>
                  <span class="text-purple-400 text-xs">C: {Float.round(entry.consciousness_level, 3)}</span>
                <% end %>
                <span class="text-gray-500 text-xs">{format_time(entry.timestamp)}</span>
              </div>
            </div>
          <% end %>
          <%= if @execution_history == [] do %>
            <div class="text-center text-gray-400 py-4">
              No executions yet. Click an action button to begin.
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp consciousness_class(level) when level >= 0.9, do: "bg-purple-500/20 text-purple-300"
  defp consciousness_class(level) when level >= 0.7, do: "bg-green-500/20 text-green-300"
  defp consciousness_class(level) when level >= 0.5, do: "bg-yellow-500/20 text-yellow-300"
  defp consciousness_class(_), do: "bg-red-500/20 text-red-300"

  defp subsystem_class(:available), do: "bg-green-500/20 text-green-300"
  defp subsystem_class(:healthy), do: "bg-green-500/20 text-green-300"
  defp subsystem_class(:active), do: "bg-blue-500/20 text-blue-300"
  defp subsystem_class(:degraded), do: "bg-yellow-500/20 text-yellow-300"
  defp subsystem_class(:unavailable), do: "bg-red-500/20 text-red-300"
  defp subsystem_class(_), do: "bg-gray-500/20 text-gray-400"

  defp subsystem_status_text(:available), do: "Available"
  defp subsystem_status_text(:healthy), do: "Healthy"
  defp subsystem_status_text(:active), do: "Active"
  defp subsystem_status_text(:degraded), do: "Degraded"
  defp subsystem_status_text(:unavailable), do: "Unavailable"
  defp subsystem_status_text(status) when is_map(status), do: "Active"
  defp subsystem_status_text(status), do: to_string(status)

  defp humanize_subsystem(name) when is_atom(name) do
    name
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize_subsystem(name), do: to_string(name)

  defp history_type_class(:action), do: "bg-blue-500/20 text-blue-300"
  defp history_type_class(:cycle), do: "bg-purple-500/20 text-purple-300"
  defp history_type_class(_), do: "bg-gray-500/20 text-gray-400"

  defp history_status_class(:success), do: "bg-green-500/20 text-green-300"
  defp history_status_class(:completed), do: "bg-green-500/20 text-green-300"
  defp history_status_class(:partial), do: "bg-yellow-500/20 text-yellow-300"
  defp history_status_class(:failed), do: "bg-red-500/20 text-red-300"
  defp history_status_class(_), do: "bg-gray-500/20 text-gray-400"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(_), do: ""
end
