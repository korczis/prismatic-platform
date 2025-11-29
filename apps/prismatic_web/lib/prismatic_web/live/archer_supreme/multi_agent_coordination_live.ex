defmodule PrismaticWeb.ArcherSupreme.MultiAgentCoordinationLive do
  @moduledoc """
  LiveView for ARCHER SUPREME Multi-Agent Coordination with network visualization.

  Task T2.2: LiveView for agent coordination visualization with network graphs

  Features:
  - Real-time agent network visualization with D3.js/Cytoscape.js integration
  - 3-phase workflow visualization (Reconnaissance → Tactical → Specialist)
  - Live agent deployment status and communication flows
  - Confidence scoring per agent and overall system
  - Interactive agent filtering and selection
  - Real-time metrics updates via Phoenix.PubSub
  - Mobile-responsive Flowbite design

  ARCHER SUPREME Pattern Library Reference:
  - Module: PrismaticPatterns.ArcherSupreme.MultiAgentCoordination
  - Function: execute/2
  - Phases: reconnaissance_agents → tactical_agents → specialist_agents
  - Coordination: Task.async parallel deployment with confidence assessment
  """
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to agent coordination updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "archer_supreme:multi_agent_coordination")

      # Start periodic updates
      Process.send_after(self(), :update_agent_network, 1500)
    end

    {:ok,
     socket
     |> assign(:current_page, :archer_supreme_agents)
     |> assign(:page_title, "Multi-Agent Coordination")
     |> assign(:active_coordination, fetch_active_coordination())
     |> assign(:agent_network, fetch_agent_network())
     |> assign(:coordination_metrics, fetch_coordination_metrics())
     |> assign(:communication_flows, fetch_communication_flows())
     |> assign(:selected_agent, nil)
     |> assign(:phase_filter, :all)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"coordination_id" => coordination_id}, _uri, socket) do
    coordination = fetch_coordination_by_id(coordination_id)

    {:noreply,
     socket
     |> assign(:active_coordination, coordination)
     |> assign(:page_title, "Coordination #{coordination_id}")
     |> load_coordination_details(coordination_id)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_agent_network, socket) do
    Process.send_after(self(), :update_agent_network, 1500)

    # Fetch updated agent network and metrics
    agent_network = fetch_agent_network()
    coordination_metrics = fetch_coordination_metrics()
    communication_flows = fetch_communication_flows()

    # Push network update to JavaScript for visualization
    push_event(socket, "update_agent_network", %{
      nodes: agent_network.nodes,
      edges: agent_network.edges,
      timestamp: DateTime.to_unix(DateTime.utc_now())
    })

    {:noreply,
     socket
     |> assign(:agent_network, agent_network)
     |> assign(:coordination_metrics, coordination_metrics)
     |> assign(:communication_flows, communication_flows)}
  end

  @impl true
  def handle_info({:agent_deployed, agent_id, phase}, socket) do
    {:noreply,
     socket
     |> assign(:agent_network, fetch_agent_network())
     |> put_flash(:info, "Agent #{agent_id} deployed in #{phase} phase")}
  end

  @impl true
  def handle_info({:phase_transition, from_phase, to_phase}, socket) do
    {:noreply,
     socket
     |> assign(:active_coordination, fetch_active_coordination())
     |> put_flash(:info, "Phase transition: #{from_phase} → #{to_phase}")}
  end

  @impl true
  def handle_info({:confidence_updated, overall_confidence}, socket) do
    {:noreply,
     socket
     |> assign(:coordination_metrics, fetch_coordination_metrics())
     |> push_event("update_confidence", %{confidence: overall_confidence})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_agent", %{"agent_id" => agent_id}, socket) do
    agent = Enum.find(socket.assigns.agent_network.nodes, fn node -> node.id == agent_id end)

    {:noreply, assign(socket, :selected_agent, agent)}
  end

  def handle_event("clear_selection", _params, socket) do
    {:noreply, assign(socket, :selected_agent, nil)}
  end

  def handle_event("filter_by_phase", %{"phase" => phase}, socket) do
    phase_atom = String.to_existing_atom(phase)

    {:noreply,
     socket
     |> assign(:phase_filter, phase_atom)
     |> assign(:agent_network, fetch_agent_network_filtered(phase_atom))}
  end

  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> assign(:active_coordination, fetch_active_coordination())
     |> assign(:agent_network, fetch_agent_network())
     |> assign(:coordination_metrics, fetch_coordination_metrics())
     |> assign(:communication_flows, fetch_communication_flows())
     |> put_flash(:info, "Agent network refreshed")}
  end

  def handle_event("start_coordination", %{"mission_spec" => mission_spec}, socket) do
    # Start coordination asynchronously
    Task.start(fn ->
      {:ok, coordination_id} = start_coordination(mission_spec)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "archer_supreme:multi_agent_coordination",
        {:coordination_started, coordination_id}
      )
    end)

    {:noreply, put_flash(socket, :info, "Starting multi-agent coordination")}
  end

  # Private functions

  defp load_coordination_details(socket, coordination_id) do
    coordination = fetch_coordination_by_id(coordination_id)

    socket
    |> assign(:active_coordination, coordination)
    |> assign(:agent_network, fetch_agent_network_for_coordination(coordination_id))
  end

  defp fetch_active_coordination do
    # Simulate active coordination
    # TODO(PLAT-12012): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.get_active() [priority:medium]
    %{
      id: "coordination-#{System.unique_integer([:positive])}",
      mission_objective: "Quality Gate Recovery - Eliminate warnings",
      current_phase: :tactical_agents,
      phases_completed: 1,
      total_phases: 3,
      agents_deployed: 12,
      overall_confidence: 0.88,
      started_at: DateTime.add(DateTime.utc_now(), -180, :second),
      status: :in_progress
    }
  end

  defp fetch_coordination_by_id(coordination_id) do
    # Simulate coordination fetch
    # TODO(PLAT-12013): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.get(coordination_id) [priority:medium]
    %{
      id: coordination_id,
      mission_objective: "Test coordination",
      current_phase: :completed,
      phases_completed: 3,
      total_phases: 3,
      agents_deployed: 15,
      overall_confidence: 0.92,
      started_at: DateTime.add(DateTime.utc_now(), -900, :second),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :completed
    }
  end

  defp fetch_agent_network do
    # Simulate agent network data for visualization
    # TODO(PLAT-12014): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.get_agent_network() [priority:medium]
    %{
      nodes: [
        # Reconnaissance Agents (Phase 1)
        %{
          id: "recon-001",
          name: "Code Analysis Agent",
          type: :reconnaissance,
          phase: :reconnaissance_agents,
          status: :active,
          confidence: 0.95,
          tasks_completed: 8,
          connections: ["tactical-001", "tactical-002"]
        },
        %{
          id: "recon-002",
          name: "Dependency Scanner",
          type: :reconnaissance,
          phase: :reconnaissance_agents,
          status: :active,
          confidence: 0.90,
          tasks_completed: 5,
          connections: ["tactical-001"]
        },
        %{
          id: "recon-003",
          name: "Pattern Detector",
          type: :reconnaissance,
          phase: :reconnaissance_agents,
          status: :active,
          confidence: 0.87,
          tasks_completed: 6,
          connections: ["tactical-002", "tactical-003"]
        },

        # Tactical Agents (Phase 2)
        %{
          id: "tactical-001",
          name: "Strategic Planner",
          type: :tactical,
          phase: :tactical_agents,
          status: :active,
          confidence: 0.92,
          tasks_completed: 4,
          connections: ["specialist-001", "specialist-002"]
        },
        %{
          id: "tactical-002",
          name: "Risk Assessor",
          type: :tactical,
          phase: :tactical_agents,
          status: :active,
          confidence: 0.88,
          tasks_completed: 3,
          connections: ["specialist-001", "specialist-003"]
        },
        %{
          id: "tactical-003",
          name: "Resource Allocator",
          type: :tactical,
          phase: :tactical_agents,
          status: :active,
          confidence: 0.85,
          tasks_completed: 2,
          connections: ["specialist-002"]
        },

        # Specialist Agents (Phase 3)
        %{
          id: "specialist-001",
          name: "Elixir Core Specialist",
          type: :specialist,
          phase: :specialist_agents,
          status: :active,
          confidence: 0.94,
          tasks_completed: 10,
          connections: []
        },
        %{
          id: "specialist-002",
          name: "Storage Architect",
          type: :specialist,
          phase: :specialist_agents,
          status: :active,
          confidence: 0.91,
          tasks_completed: 7,
          connections: []
        },
        %{
          id: "specialist-003",
          name: "Quality Gate Enforcer",
          type: :specialist,
          phase: :specialist_agents,
          status: :active,
          confidence: 0.89,
          tasks_completed: 5,
          connections: []
        }
      ],
      edges: [
        %{from: "recon-001", to: "tactical-001", type: :intelligence_flow, weight: 0.9},
        %{from: "recon-001", to: "tactical-002", type: :intelligence_flow, weight: 0.85},
        %{from: "recon-002", to: "tactical-001", type: :intelligence_flow, weight: 0.88},
        %{from: "recon-003", to: "tactical-002", type: :intelligence_flow, weight: 0.87},
        %{from: "recon-003", to: "tactical-003", type: :intelligence_flow, weight: 0.82},
        %{from: "tactical-001", to: "specialist-001", type: :task_assignment, weight: 0.92},
        %{from: "tactical-001", to: "specialist-002", type: :task_assignment, weight: 0.90},
        %{from: "tactical-002", to: "specialist-001", type: :task_assignment, weight: 0.88},
        %{from: "tactical-002", to: "specialist-003", type: :task_assignment, weight: 0.86},
        %{from: "tactical-003", to: "specialist-002", type: :task_assignment, weight: 0.85}
      ]
    }
  end

  defp fetch_agent_network_filtered(phase) when phase == :all do
    fetch_agent_network()
  end

  defp fetch_agent_network_filtered(phase) do
    network = fetch_agent_network()

    filtered_nodes = Enum.filter(network.nodes, fn node -> node.phase == phase end)
    node_ids = MapSet.new(Enum.map(filtered_nodes, & &1.id))

    filtered_edges =
      Enum.filter(network.edges, fn edge ->
        MapSet.member?(node_ids, edge.from) and MapSet.member?(node_ids, edge.to)
      end)

    %{nodes: filtered_nodes, edges: filtered_edges}
  end

  defp fetch_agent_network_for_coordination(_coordination_id) do
    fetch_agent_network()
  end

  defp fetch_coordination_metrics do
    # Simulate coordination metrics
    # TODO(PLAT-12015): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.get_metrics() [priority:medium]
    %{
      total_agents: 12,
      reconnaissance_agents: 3,
      tactical_agents: 4,
      specialist_agents: 5,
      active_agents: 11,
      idle_agents: 1,
      overall_confidence: 0.88,
      average_task_completion_time: 4.5,
      total_tasks_completed: 53,
      communication_efficiency: 0.92
    }
  end

  defp fetch_communication_flows do
    # Simulate communication flows for real-time visualization
    # TODO(PLAT-12016): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.get_communication_flows() [priority:medium]
    [
      %{
        from: "recon-001",
        to: "tactical-001",
        message_type: :intelligence_report,
        timestamp: DateTime.add(DateTime.utc_now(), -5, :second),
        size_bytes: 2048
      },
      %{
        from: "tactical-001",
        to: "specialist-001",
        message_type: :task_assignment,
        timestamp: DateTime.add(DateTime.utc_now(), -3, :second),
        size_bytes: 512
      },
      %{
        from: "recon-002",
        to: "tactical-001",
        message_type: :intelligence_report,
        timestamp: DateTime.add(DateTime.utc_now(), -2, :second),
        size_bytes: 1536
      }
    ]
  end

  defp start_coordination(_mission_spec) do
    # Simulate coordination start
    # TODO(PLAT-12017): Replace with actual PrismaticPatterns.ArcherSupreme.MultiAgentCoordination.execute(mission_spec) [priority:high]
    coordination_id = "coordination-#{System.unique_integer([:positive])}"
    {:ok, coordination_id}
  end

  defp get_agent_type_color(type) do
    case type do
      :reconnaissance -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
      :tactical -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"
      :specialist -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
    end
  end

  defp get_confidence_color(confidence) do
    cond do
      confidence >= 0.90 -> "text-green-600 dark:text-green-400"
      confidence >= 0.75 -> "text-blue-600 dark:text-blue-400"
      confidence >= 0.60 -> "text-yellow-600 dark:text-yellow-400"
      true -> "text-orange-600 dark:text-orange-400"
    end
  end

  defp get_phase_name(phase) do
    case phase do
      :reconnaissance_agents -> "Reconnaissance"
      :tactical_agents -> "Tactical"
      :specialist_agents -> "Specialist"
      _ -> "Unknown"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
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
                  Multi-Agent Coordination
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
              Real-time visualization of agent network topology, communication flows, and coordination patterns
            </p>
          </div>
          <div class="mt-4 flex md:mt-0 md:ml-4 space-x-3">
            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-lg shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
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
          <span class="text-sm text-gray-600 dark:text-gray-400">Live network updates every 1.5 seconds</span>
        </div>
      </div>
      
    <!-- MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- COORDINATION OVERVIEW -->
        <%= if @active_coordination do %>
          <div class="mb-8">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Active Coordination
            </h2>

            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-4">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Mission</p>
                  <p class="text-base font-semibold text-gray-900 dark:text-white">
                    {@active_coordination.mission_objective}
                  </p>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Current Phase</p>
                  <p class="text-base font-semibold text-gray-900 dark:text-white">
                    {get_phase_name(@active_coordination.current_phase)}
                  </p>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Agents Deployed</p>
                  <p class="text-base font-semibold text-gray-900 dark:text-white">
                    {@active_coordination.agents_deployed}
                  </p>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Overall Confidence</p>
                  <p class={"text-base font-semibold #{get_confidence_color(@active_coordination.overall_confidence)}"}>
                    {trunc(@active_coordination.overall_confidence * 100)}%
                  </p>
                </div>
              </div>
              
    <!-- Phase Progress -->
              <div>
                <div class="flex items-center justify-between mb-2">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                    Phase Progress: {@active_coordination.phases_completed}/{@active_coordination.total_phases}
                  </span>
                  <span class="text-sm text-gray-600 dark:text-gray-400">
                    {trunc(@active_coordination.phases_completed / @active_coordination.total_phases * 100)}%
                  </span>
                </div>
                <div class="w-full bg-gray-200 rounded-full h-2.5 dark:bg-gray-700">
                  <div
                    class="bg-blue-600 h-2.5 rounded-full transition-all duration-500"
                    style={"width: #{@active_coordination.phases_completed / @active_coordination.total_phases * 100}%"}
                  >
                  </div>
                </div>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- PHASE FILTER -->
        <div class="mb-6">
          <label class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2 block">
            Filter by Phase:
          </label>
          <div class="flex space-x-2">
            <button
              phx-click="filter_by_phase"
              phx-value-phase="all"
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @phase_filter == :all, do: "bg-blue-600 text-white", else: "bg-white text-gray-700 border border-gray-300 hover:bg-gray-50"} dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"}
            >
              All Phases
            </button>
            <button
              phx-click="filter_by_phase"
              phx-value-phase="reconnaissance_agents"
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @phase_filter == :reconnaissance_agents, do: "bg-blue-600 text-white", else: "bg-white text-gray-700 border border-gray-300 hover:bg-gray-50"} dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"}
            >
              Reconnaissance
            </button>
            <button
              phx-click="filter_by_phase"
              phx-value-phase="tactical_agents"
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @phase_filter == :tactical_agents, do: "bg-purple-600 text-white", else: "bg-white text-gray-700 border border-gray-300 hover:bg-gray-50"} dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"}
            >
              Tactical
            </button>
            <button
              phx-click="filter_by_phase"
              phx-value-phase="specialist_agents"
              class={"px-4 py-2 rounded-lg text-sm font-medium #{if @phase_filter == :specialist_agents, do: "bg-green-600 text-white", else: "bg-white text-gray-700 border border-gray-300 hover:bg-gray-50"} dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"}
            >
              Specialist
            </button>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- AGENT NETWORK VISUALIZATION (Left - 2/3 width) -->
          <div class="lg:col-span-2">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Agent Network Topology
              </h3>
              
    <!-- Network Canvas -->
              <div
                class="bg-gray-50 dark:bg-gray-900 rounded-lg border border-gray-200 dark:border-gray-700 p-4"
                style="height: 500px;"
              >
                <div id="agent-network-canvas" phx-hook="AgentNetworkVisualization" class="w-full h-full">
                  <!-- D3.js or Cytoscape.js visualization will be injected here -->
                  <div class="flex items-center justify-center h-full text-gray-500 dark:text-gray-400">
                    <div class="text-center">
                      <.icon name="hero-cpu-chip" class="w-16 h-16 mx-auto mb-4" />
                      <p class="text-sm">Network visualization loading...</p>
                      <p class="text-xs mt-2">
                        {length(@agent_network.nodes)} agents, {length(@agent_network.edges)} connections
                      </p>
                    </div>
                  </div>
                </div>
              </div>
              
    <!-- Legend -->
              <div class="mt-4 flex items-center justify-center space-x-6">
                <div class="flex items-center space-x-2">
                  <div class="w-3 h-3 rounded-full bg-blue-500"></div>
                  <span class="text-xs text-gray-600 dark:text-gray-400">Reconnaissance</span>
                </div>
                <div class="flex items-center space-x-2">
                  <div class="w-3 h-3 rounded-full bg-purple-500"></div>
                  <span class="text-xs text-gray-600 dark:text-gray-400">Tactical</span>
                </div>
                <div class="flex items-center space-x-2">
                  <div class="w-3 h-3 rounded-full bg-green-500"></div>
                  <span class="text-xs text-gray-600 dark:text-gray-400">Specialist</span>
                </div>
              </div>
            </div>
          </div>
          
    <!-- AGENT DETAILS (Right - 1/3 width) -->
          <div class="lg:col-span-1">
            <%= if @selected_agent do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
                <div class="flex items-start justify-between mb-4">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    Agent Details
                  </h3>
                  <button
                    phx-click="clear_selection"
                    class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                  >
                    <.icon name="hero-x-mark" class="w-5 h-5" />
                  </button>
                </div>

                <div class="space-y-4">
                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Agent ID</p>
                    <p class="text-base font-mono text-gray-900 dark:text-white">{@selected_agent.id}</p>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Name</p>
                    <p class="text-base text-gray-900 dark:text-white">{@selected_agent.name}</p>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Type</p>
                    <span class={"px-3 py-1 rounded-full text-xs font-medium #{get_agent_type_color(@selected_agent.type)}"}>
                      {String.upcase(to_string(@selected_agent.type))}
                    </span>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Phase</p>
                    <p class="text-base text-gray-900 dark:text-white">{get_phase_name(@selected_agent.phase)}</p>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Status</p>
                    <span class="px-3 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                      {String.upcase(to_string(@selected_agent.status))}
                    </span>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Confidence Score</p>
                    <div class="flex items-center space-x-2">
                      <div class="flex-1 bg-gray-200 rounded-full h-2 dark:bg-gray-700">
                        <div
                          class="bg-blue-600 h-2 rounded-full"
                          style={"width: #{@selected_agent.confidence * 100}%"}
                        >
                        </div>
                      </div>
                      <span class={"text-sm font-semibold #{get_confidence_color(@selected_agent.confidence)}"}>
                        {trunc(@selected_agent.confidence * 100)}%
                      </span>
                    </div>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Tasks Completed</p>
                    <p class="text-2xl font-bold text-gray-900 dark:text-white">{@selected_agent.tasks_completed}</p>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-2">Connections</p>
                    <div class="space-y-1">
                      <%= for connection_id <- @selected_agent.connections do %>
                        <div class="text-xs font-mono text-gray-700 dark:text-gray-300 bg-gray-50 dark:bg-gray-700 rounded px-2 py-1">
                          {connection_id}
                        </div>
                      <% end %>
                    </div>
                  </div>
                </div>
              </div>
            <% else %>
              <div class="bg-gray-50 dark:bg-gray-700 rounded-lg border border-gray-200 dark:border-gray-600 p-6 text-center">
                <.icon name="hero-cursor-arrow-ripple" class="w-12 h-12 mx-auto mb-3 text-gray-400" />
                <p class="text-sm text-gray-600 dark:text-gray-400">
                  Click on an agent in the network to view details
                </p>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- COORDINATION METRICS -->
        <div class="mt-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Coordination Metrics
          </h2>

          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Total Agents</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@coordination_metrics.total_agents}
                  </p>
                </div>
                <.icon name="hero-users" class="w-12 h-12 text-blue-500" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Active Agents</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@coordination_metrics.active_agents}
                  </p>
                </div>
                <.icon name="hero-bolt" class="w-12 h-12 text-green-500" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Tasks Completed</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {@coordination_metrics.total_tasks_completed}
                  </p>
                </div>
                <.icon name="hero-check-circle" class="w-12 h-12 text-purple-500" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Communication Efficiency</p>
                  <p class="text-3xl font-bold text-gray-900 dark:text-white">
                    {trunc(@coordination_metrics.communication_efficiency * 100)}%
                  </p>
                </div>
                <.icon name="hero-signal" class="w-12 h-12 text-orange-500" />
              </div>
            </div>
          </div>
        </div>
        
    <!-- RECENT COMMUNICATION FLOWS -->
        <div class="mt-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Recent Communication Flows
          </h2>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    From
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    To
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Message Type
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Size
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Timestamp
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for flow <- @communication_flows do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {flow.from}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {flow.to}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {String.replace(to_string(flow.message_type), "_", " ") |> String.capitalize()}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {flow.size_bytes} bytes
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                      {format_datetime(flow.timestamp)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
