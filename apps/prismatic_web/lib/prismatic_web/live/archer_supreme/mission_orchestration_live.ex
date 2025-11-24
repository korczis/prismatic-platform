defmodule PrismaticWeb.ArcherSupreme.MissionOrchestrationLive do
  @moduledoc """
  LiveView dashboard for ARCHER SUPREME mission orchestration with real-time progress monitoring.

  Task T1.2: LiveView dashboard for mission orchestration with real-time progress

  Features:
  - Real-time mission execution progress across all 5 phases
  - Live metrics display (agents deployed, operations executed, warnings eliminated)
  - Interactive mission control interface
  - Phase-by-phase status visualization
  - Phoenix.PubSub integration for live updates
  - Mobile-responsive Flowbite design

  ARCHER SUPREME Pattern Library Reference:
  - Module: PrismaticPatterns.ArcherSupreme
  - Function: execute_impossible_mission/2
  - 5 Phases: Multi-Agent Coordination → Strategic-Tactical Synthesis → Risk-Stratified Operations → Crisis Recovery → Quality Gate Enforcement
  """
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to mission updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "archer_supreme:missions")

      # Start periodic updates for simulation
      Process.send_after(self(), :update_metrics, 2000)
    end

    {:ok,
     socket
     |> assign(:current_page, :archer_supreme)
     |> assign(:page_title, "ARCHER SUPREME Mission Orchestration")
     |> assign(:active_mission, fetch_active_mission())
     |> assign(:mission_history, fetch_mission_history())
     |> assign(:live_metrics, fetch_live_metrics())
     |> assign(:phase_status, fetch_phase_status())
     |> assign(:show_mission_modal, false)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"mission_id" => mission_id}, _uri, socket) do
    mission = fetch_mission_by_id(mission_id)

    {:noreply,
     socket
     |> assign(:active_mission, mission)
     |> assign(:page_title, "Mission #{mission_id}")
     |> load_mission_details(mission_id)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    Process.send_after(self(), :update_metrics, 2000)

    # Fetch updated metrics
    live_metrics = fetch_live_metrics()
    phase_status = fetch_phase_status()

    # Push chart updates to JavaScript
    push_event(socket, "update_mission_chart", %{
      agents_deployed: live_metrics.agents_deployed,
      operations_executed: live_metrics.operations_executed,
      warnings_eliminated: live_metrics.warnings_eliminated,
      timestamp: DateTime.to_unix(DateTime.utc_now())
    })

    {:noreply,
     socket
     |> assign(:live_metrics, live_metrics)
     |> assign(:phase_status, phase_status)
     |> update_active_mission()}
  end

  @impl true
  def handle_info({:mission_started, mission_id}, socket) do
    {:noreply,
     socket
     |> assign(:active_mission, fetch_mission_by_id(mission_id))
     |> put_flash(:info, "Mission #{mission_id} started")}
  end

  @impl true
  def handle_info({:mission_phase_completed, _mission_id, phase}, socket) do
    {:noreply,
     socket
     |> assign(:phase_status, fetch_phase_status())
     |> put_flash(:info, "Phase #{phase} completed")}
  end

  @impl true
  def handle_info({:mission_completed, mission_id, result}, socket) do
    {:noreply,
     socket
     |> assign(:active_mission, nil)
     |> assign(:mission_history, fetch_mission_history())
     |> put_flash(:success, "Mission #{mission_id} completed: #{result.status}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_mission", %{"objective" => objective, "mission_type" => mission_type}, socket) do
    mission_spec = %{
      objective: objective,
      critical_blockers: [],
      resource_authority: :unlimited,
      deadline: :immediate,
      mission_type: String.to_existing_atom(mission_type)
    }

    # Start mission asynchronously
    Task.start(fn ->
      case start_mission(mission_spec) do
        {:ok, mission_id} ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "archer_supreme:missions",
            {:mission_started, mission_id}
          )

        {:error, reason} ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "archer_supreme:missions",
            {:mission_error, reason}
          )
      end
    end)

    {:noreply,
     socket
     |> assign(:show_mission_modal, false)
     |> put_flash(:info, "Starting mission: #{objective}")}
  end

  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> assign(:active_mission, fetch_active_mission())
     |> assign(:mission_history, fetch_mission_history())
     |> assign(:live_metrics, fetch_live_metrics())
     |> assign(:phase_status, fetch_phase_status())
     |> put_flash(:info, "Mission data refreshed")}
  end

  def handle_event("show_mission_modal", _params, socket) do
    {:noreply, assign(socket, :show_mission_modal, true)}
  end

  def handle_event("hide_mission_modal", _params, socket) do
    {:noreply, assign(socket, :show_mission_modal, false)}
  end

  def handle_event("cancel_mission", %{"mission_id" => mission_id}, socket) do
    case cancel_mission(mission_id) do
      :ok ->
        {:noreply,
         socket
         |> assign(:active_mission, nil)
         |> put_flash(:info, "Mission #{mission_id} cancelled")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel mission: #{reason}")}
    end
  end

  # Private functions

  defp load_mission_details(socket, mission_id) do
    mission = fetch_mission_by_id(mission_id)

    socket
    |> assign(:active_mission, mission)
    |> assign(:phase_status, fetch_phase_status_for_mission(mission_id))
  end

  defp update_active_mission(socket) do
    case socket.assigns.active_mission do
      nil -> socket
      mission -> assign(socket, :active_mission, fetch_mission_by_id(mission.id))
    end
  end

  defp fetch_active_mission do
    # Simulate active mission data
    # TODO(PLAT-12005): Replace with actual PrismaticPatterns.ArcherSupreme.get_active_mission() [priority:medium]
    %{
      id: "mission-#{System.unique_integer([:positive])}",
      objective: "Quality Gate Recovery - Eliminate 100 compilation warnings",
      mission_type: :quality_gate_recovery,
      status: :in_progress,
      current_phase: :strategic_tactical_synthesis,
      phases_completed: 2,
      total_phases: 5,
      started_at: DateTime.add(DateTime.utc_now(), -300, :second),
      estimated_completion: DateTime.add(DateTime.utc_now(), 600, :second),
      resource_authority: :unlimited,
      confidence_level: :high
    }
  end

  defp fetch_mission_by_id(mission_id) do
    # Simulate mission fetch
    # TODO(PLAT-12006): Replace with actual PrismaticPatterns.ArcherSupreme.get_mission(mission_id) [priority:medium]
    %{
      id: mission_id,
      objective: "Test mission",
      mission_type: :quality_gate_recovery,
      status: :completed,
      current_phase: :completed,
      phases_completed: 5,
      total_phases: 5,
      started_at: DateTime.add(DateTime.utc_now(), -3600, :second),
      completed_at: DateTime.utc_now(),
      resource_authority: :unlimited,
      confidence_level: :archer_level
    }
  end

  defp fetch_mission_history do
    # Simulate mission history
    # TODO(PLAT-12007): Replace with actual PrismaticPatterns.ArcherSupreme.list_missions() [priority:medium]
    [
      %{
        id: "mission-001",
        objective: "Quality Gate Recovery",
        mission_type: :quality_gate_recovery,
        status: :completed,
        phases_completed: 5,
        started_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        completed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        result: :impossible_achieved
      },
      %{
        id: "mission-002",
        objective: "Technical Debt Elimination",
        mission_type: :technical_debt_elimination,
        status: :completed,
        phases_completed: 5,
        started_at: DateTime.add(DateTime.utc_now(), -14_400, :second),
        completed_at: DateTime.add(DateTime.utc_now(), -10_800, :second),
        result: :impossible_achieved
      }
    ]
  end

  defp fetch_live_metrics do
    # Simulate live metrics
    # TODO(PLAT-12008): Replace with actual PrismaticPatterns.ArcherSupreme.get_metrics() [priority:medium]
    base_agents = 15
    base_operations = 42
    base_warnings = 87

    %{
      agents_deployed: base_agents + :rand.uniform(5),
      operations_executed: base_operations + :rand.uniform(10),
      warnings_eliminated: base_warnings + :rand.uniform(13),
      zero_regressions: true,
      average_confidence: 0.92 + :rand.uniform() * 0.05,
      total_duration_minutes: 45 + :rand.uniform(15)
    }
  end

  defp fetch_phase_status do
    # Simulate phase status
    # TODO(PLAT-12009): Replace with actual PrismaticPatterns.ArcherSupreme.get_phase_status() [priority:medium]
    [
      %{
        phase: 1,
        name: "Multi-Agent Coordination",
        status: :completed,
        progress: 100,
        agents_deployed: 8,
        duration_minutes: 12,
        confidence_score: 0.95
      },
      %{
        phase: 2,
        name: "Strategic-Tactical Synthesis",
        status: :completed,
        progress: 100,
        recommendations_generated: 15,
        duration_minutes: 8,
        confidence_score: 0.90
      },
      %{
        phase: 3,
        name: "Risk-Stratified Operations",
        status: :in_progress,
        progress: 65,
        operations_executed: 27,
        operations_remaining: 15,
        duration_minutes: 18,
        confidence_score: 0.88
      },
      %{
        phase: 4,
        name: "Crisis Recovery Protocols",
        status: :pending,
        progress: 0,
        duration_minutes: 0,
        confidence_score: nil
      },
      %{
        phase: 5,
        name: "Quality Gate Enforcement",
        status: :pending,
        progress: 0,
        gates_to_validate: 7,
        duration_minutes: 0,
        confidence_score: nil
      }
    ]
  end

  defp fetch_phase_status_for_mission(_mission_id) do
    fetch_phase_status()
  end

  defp start_mission(_mission_spec) do
    # Simulate mission start
    # TODO(PLAT-12010): Replace with actual PrismaticPatterns.ArcherSupreme.execute_impossible_mission(mission_spec) [priority:high]
    mission_id = "mission-#{System.unique_integer([:positive])}"
    {:ok, mission_id}
  end

  defp cancel_mission(_mission_id) do
    # Simulate mission cancellation
    # TODO(PLAT-12011): Replace with actual PrismaticPatterns.ArcherSupreme.cancel_mission(mission_id) [priority:medium]
    :ok
  end

  defp get_phase_status_color(status) do
    case status do
      :completed -> "bg-green-50 border-green-200"
      :in_progress -> "bg-blue-50 border-blue-200"
      :pending -> "bg-gray-50 border-gray-200"
      :failed -> "bg-red-50 border-red-200"
    end
  end

  defp get_phase_status_badge_color(status) do
    case status do
      :completed -> "bg-green-100 text-green-800"
      :in_progress -> "bg-blue-100 text-blue-800"
      :pending -> "bg-gray-100 text-gray-800"
      :failed -> "bg-red-100 text-red-800"
    end
  end

  defp get_mission_type_label(mission_type) do
    case mission_type do
      :quality_gate_recovery -> "Quality Gate Recovery"
      :technical_debt_elimination -> "Technical Debt Elimination"
      :crisis_recovery -> "Crisis Recovery"
      :ecosystem_evolution -> "Ecosystem Evolution"
      :impossible_debugging -> "Impossible Debugging"
      _ -> "Unknown Mission Type"
    end
  end

  defp get_confidence_level_badge(confidence_level) do
    case confidence_level do
      :archer_level -> "bg-green-100 text-green-800"
      :high -> "bg-blue-100 text-blue-800"
      :medium -> "bg-yellow-100 text-yellow-800"
      :low -> "bg-orange-100 text-orange-800"
      _ -> "bg-gray-100 text-gray-800"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp format_duration(started_at, completed_at_or_now) do
    diff_seconds = DateTime.diff(completed_at_or_now, started_at, :second)
    minutes = div(diff_seconds, 60)
    seconds = rem(diff_seconds, 60)

    "#{minutes}m #{seconds}s"
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <nav class="flex" aria-label="Breadcrumb">
          <ol class="inline-flex items-center space-x-1 md:space-x-3">
            <li class="inline-flex items-center">
              <.link
                navigate="/"
                class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-400 dark:hover:text-white"
              >
                <.icon name="hero-home" class="w-4 h-4 mr-2" /> Home
              </.link>
            </li>
            <li>
              <div class="flex items-center">
                <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400" />
                <.link
                  navigate="/archer-supreme"
                  class="ml-1 text-sm font-medium text-gray-700 hover:text-blue-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                >
                  ARCHER SUPREME
                </.link>
              </div>
            </li>
            <li aria-current="page">
              <div class="flex items-center">
                <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400" />
                <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                  Mission Orchestration
                </span>
              </div>
            </li>
          </ol>
        </nav>
      </div>
      
    <!-- PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <div class="flex-1 min-w-0">
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              {@page_title}
            </h1>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Real-time monitoring and control for impossible mission execution across all 5 ARCHER SUPREME phases
            </p>
          </div>
          <div class="mt-4 flex md:mt-0 md:ml-4 space-x-3">
            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-lg shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
            </button>

            <button
              phx-click="show_mission_modal"
              class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Start New Mission
            </button>
          </div>
        </div>
      </div>
      
    <!-- LIVE STATUS INDICATOR -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-4">
        <div class="flex items-center space-x-2">
          <div class="flex h-2 w-2 items-center">
            <div class="animate-pulse h-2 w-2 rounded-full bg-green-500"></div>
          </div>
          <span class="text-sm text-gray-600 dark:text-gray-400">Live updates every 2 seconds</span>
        </div>
      </div>
      
    <!-- MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- ACTIVE MISSION SECTION -->
        <%= if @active_mission do %>
          <div class="mb-8">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Active Mission
            </h2>

            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <!-- Mission Header -->
              <div class="flex items-start justify-between mb-6">
                <div class="flex-1">
                  <div class="flex items-center space-x-3 mb-2">
                    <span class={"px-3 py-1 rounded-full text-sm font-medium #{get_phase_status_badge_color(@active_mission.status)}"}>
                      {String.upcase(to_string(@active_mission.status))}
                    </span>
                    <span class="px-3 py-1 rounded-full text-sm font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                      {get_mission_type_label(@active_mission.mission_type)}
                    </span>
                    <span class={"px-3 py-1 rounded-full text-sm font-medium #{get_confidence_level_badge(@active_mission.confidence_level)}"}>
                      Confidence: {String.upcase(to_string(@active_mission.confidence_level))}
                    </span>
                  </div>
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    {@active_mission.objective}
                  </h3>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                    Mission ID: {@active_mission.id}
                  </p>
                </div>

                <button
                  phx-click="cancel_mission"
                  phx-value-mission_id={@active_mission.id}
                  class="inline-flex items-center px-3 py-2 border border-red-300 rounded-lg shadow-sm text-sm font-medium text-red-700 bg-white hover:bg-red-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 dark:bg-gray-800 dark:text-red-400 dark:border-red-600 dark:hover:bg-gray-700"
                >
                  <.icon name="hero-x-mark" class="w-4 h-4 mr-2" /> Cancel Mission
                </button>
              </div>
              
    <!-- Mission Progress -->
              <div class="mb-6">
                <div class="flex items-center justify-between mb-2">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                    Overall Progress: Phase {@active_mission.phases_completed}/{@active_mission.total_phases}
                  </span>
                  <span class="text-sm text-gray-600 dark:text-gray-400">
                    {trunc(@active_mission.phases_completed / @active_mission.total_phases * 100)}%
                  </span>
                </div>
                <div class="w-full bg-gray-200 rounded-full h-3 dark:bg-gray-700">
                  <div
                    class="bg-blue-600 h-3 rounded-full transition-all duration-500"
                    style={"width: #{@active_mission.phases_completed / @active_mission.total_phases * 100}%"}
                  >
                  </div>
                </div>
              </div>
              
    <!-- Mission Timing -->
              <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-6">
                <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Started</p>
                  <p class="text-lg font-semibold text-gray-900 dark:text-white">
                    {format_datetime(@active_mission.started_at)}
                  </p>
                </div>

                <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Duration</p>
                  <p class="text-lg font-semibold text-gray-900 dark:text-white">
                    {format_duration(@active_mission.started_at, DateTime.utc_now())}
                  </p>
                </div>

                <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Est. Completion</p>
                  <p class="text-lg font-semibold text-gray-900 dark:text-white">
                    {format_datetime(@active_mission.estimated_completion)}
                  </p>
                </div>
              </div>
              
    <!-- Phase Status Cards -->
              <div class="space-y-4">
                <h4 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">
                  Phase Breakdown
                </h4>

                <%= for phase <- @phase_status do %>
                  <div class={"rounded-lg border-2 p-4 #{get_phase_status_color(phase.status)}"}>
                    <div class="flex items-start justify-between mb-3">
                      <div>
                        <div class="flex items-center space-x-2 mb-1">
                          <span class="text-sm font-bold text-gray-700 dark:text-gray-300">
                            Phase {phase.phase}
                          </span>
                          <span class={"px-2 py-0.5 rounded text-xs font-medium #{get_phase_status_badge_color(phase.status)}"}>
                            {String.upcase(to_string(phase.status))}
                          </span>
                        </div>
                        <h5 class="text-base font-semibold text-gray-900 dark:text-white">
                          {phase.name}
                        </h5>
                      </div>

                      <%= if phase.confidence_score do %>
                        <div class="text-right">
                          <p class="text-xs text-gray-600 dark:text-gray-400">Confidence</p>
                          <p class="text-sm font-bold text-blue-600 dark:text-blue-400">
                            {trunc(phase.confidence_score * 100)}%
                          </p>
                        </div>
                      <% end %>
                    </div>
                    
    <!-- Phase Progress Bar -->
                    <%= if phase.status != :pending do %>
                      <div class="mb-3">
                        <div class="flex items-center justify-between mb-1">
                          <span class="text-xs text-gray-600 dark:text-gray-400">Progress</span>
                          <span class="text-xs text-gray-600 dark:text-gray-400">{phase.progress}%</span>
                        </div>
                        <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-600">
                          <div
                            class={"#{if phase.status == :completed, do: "bg-green-500", else: "bg-blue-500"} h-2 rounded-full transition-all duration-500"}
                            style={"width: #{phase.progress}%"}
                          >
                          </div>
                        </div>
                      </div>
                    <% end %>
                    
    <!-- Phase Metrics -->
                    <div class="grid grid-cols-2 md:grid-cols-4 gap-2 text-xs">
                      <%= if Map.has_key?(phase, :agents_deployed) do %>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Agents:</span>
                          <span class="font-semibold text-gray-900 dark:text-white ml-1">{phase.agents_deployed}</span>
                        </div>
                      <% end %>

                      <%= if Map.has_key?(phase, :operations_executed) do %>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Operations:</span>
                          <span class="font-semibold text-gray-900 dark:text-white ml-1">{phase.operations_executed}</span>
                        </div>
                      <% end %>

                      <%= if Map.has_key?(phase, :operations_remaining) do %>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Remaining:</span>
                          <span class="font-semibold text-gray-900 dark:text-white ml-1">{phase.operations_remaining}</span>
                        </div>
                      <% end %>

                      <div>
                        <span class="text-gray-600 dark:text-gray-400">Duration:</span>
                        <span class="font-semibold text-gray-900 dark:text-white ml-1">{phase.duration_minutes}m</span>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% else %>
          <div class="mb-8">
            <div class="bg-blue-50 dark:bg-blue-900 border border-blue-200 dark:border-blue-700 rounded-lg p-6 text-center">
              <.icon name="hero-information-circle" class="w-12 h-12 mx-auto mb-3 text-blue-600 dark:text-blue-400" />
              <h3 class="text-lg font-semibold text-blue-900 dark:text-blue-100 mb-2">
                No Active Mission
              </h3>
              <p class="text-sm text-blue-700 dark:text-blue-300 mb-4">
                Start a new mission to see real-time orchestration progress
              </p>
              <button
                phx-click="show_mission_modal"
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Start New Mission
              </button>
            </div>
          </div>
        <% end %>
        
    <!-- LIVE METRICS SECTION -->
        <div class="mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Live Metrics
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
            <!-- Agents Deployed -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Agents Deployed</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@live_metrics.agents_deployed}
                  </p>
                </div>
                <.icon name="hero-users" class="w-12 h-12 text-blue-500" />
              </div>
            </div>
            
    <!-- Operations Executed -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Operations Executed</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@live_metrics.operations_executed}
                  </p>
                </div>
                <.icon name="hero-bolt" class="w-12 h-12 text-green-500" />
              </div>
            </div>
            
    <!-- Warnings Eliminated -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Warnings Eliminated</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@live_metrics.warnings_eliminated}
                  </p>
                </div>
                <.icon name="hero-check-circle" class="w-12 h-12 text-purple-500" />
              </div>
            </div>
            
    <!-- Average Confidence -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Avg. Confidence</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {trunc(@live_metrics.average_confidence * 100)}%
                  </p>
                </div>
                <.icon name="hero-chart-bar" class="w-12 h-12 text-orange-500" />
              </div>
            </div>
          </div>
        </div>
        
    <!-- MISSION HISTORY SECTION -->
        <div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Mission History
          </h2>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Mission ID
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Objective
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Type
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Status
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Duration
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Result
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for mission <- @mission_history do %>
                  <tr
                    class="hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer"
                    phx-click="view_mission"
                    phx-value-mission_id={mission.id}
                  >
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                      {mission.id}
                    </td>
                    <td class="px-6 py-4 text-sm text-gray-700 dark:text-gray-300">
                      {mission.objective}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {get_mission_type_label(mission.mission_type)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={"px-2 py-1 rounded-full text-xs font-medium #{get_phase_status_badge_color(mission.status)}"}>
                        {String.upcase(to_string(mission.status))}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {format_duration(mission.started_at, mission.completed_at)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {String.upcase(to_string(mission.result))}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>

    <!-- NEW MISSION MODAL (Conditional Rendering) -->
    <%= if @show_mission_modal do %>
      <div class="fixed inset-0 z-50 overflow-y-auto" aria-labelledby="modal-title" role="dialog" aria-modal="true">
        <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
          <!-- Background overlay -->
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" phx-click="hide_mission_modal"></div>
          
    <!-- Modal panel -->
          <div class="inline-block align-bottom bg-white rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full dark:bg-gray-800">
            <div class="bg-white px-4 pt-5 pb-4 sm:p-6 sm:pb-4 dark:bg-gray-800">
              <div class="space-y-4">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                  Start New Mission
                </h3>

                <.form for={%{}} phx-submit="start_mission">
                  <div class="space-y-4">
                    <div>
                      <label for="objective" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                        Mission Objective
                      </label>
                      <input
                        type="text"
                        name="objective"
                        id="objective"
                        required
                        placeholder="e.g., Eliminate 100 compilation warnings"
                        class="block w-full rounded-lg border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                      />
                    </div>

                    <div>
                      <label for="mission_type" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                        Mission Type
                      </label>
                      <select
                        name="mission_type"
                        id="mission_type"
                        required
                        class="block w-full rounded-lg border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                      >
                        <option value="quality_gate_recovery">Quality Gate Recovery</option>
                        <option value="technical_debt_elimination">Technical Debt Elimination</option>
                        <option value="crisis_recovery">Crisis Recovery</option>
                        <option value="ecosystem_evolution">Ecosystem Evolution</option>
                        <option value="impossible_debugging">Impossible Debugging</option>
                      </select>
                    </div>

                    <div class="flex justify-end space-x-3 pt-4">
                      <button
                        type="button"
                        phx-click="hide_mission_modal"
                        class="px-4 py-2 border border-gray-300 rounded-lg text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                      >
                        Cancel
                      </button>
                      <button
                        type="submit"
                        class="px-4 py-2 border border-transparent rounded-lg text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                      >
                        Start Mission
                      </button>
                    </div>
                  </div>
                </.form>
              </div>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end
end
