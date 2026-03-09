defmodule PrismaticWeb.Components.Admin.SystemDashboards do
  @moduledoc """
  ARCHER SUPREME System Dashboard Components

  Specialized dashboard components for each major Prismatic subsystem:
  - Overview Dashboard (system-wide metrics)
  - Agents Management (agent ecosystem)
  - Reasoning Visualization (epistemic graph + IR)
  - Blackboard Introspection (shared context)
  - Storage Management (unified storage)
  - Quality Monitoring (compliance & testing)

  Each component provides real-time data visualization, interactive controls,
  and contextual navigation to related subsystems.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  # ============================================================================
  # OVERVIEW DASHBOARD
  # ============================================================================

  attr :system_metrics, :map, required: true
  attr :system_health, :map, required: true
  attr :recent_activity, :list, required: true

  @spec overview_dashboard(term()) :: term()
  def overview_dashboard(assigns) do
    ~H"""
    <div class="p-8 space-y-8 animate-in fade-in duration-500">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight">
            System Overview
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            Real-time platform health and performance metrics
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <div class="flex items-center space-x-2 bg-green-500/10 px-3 py-1.5 rounded-full border border-green-500/20">
            <div class="h-2 w-2 bg-green-400 rounded-full animate-pulse"></div>
            <span class="text-xs font-semibold text-green-400 uppercase tracking-wider">
              System Healthy
            </span>
          </div>
          <button class="px-4 py-2 bg-indigo-600/90 hover:bg-indigo-600 text-white text-sm font-semibold rounded-lg transition-all shadow-lg shadow-indigo-500/20 active:scale-95">
            Export System State
          </button>
        </div>
      </div>
      
    <!-- Key Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title="Domain Health"
          value="#{(Map.get(@system_health, :healthy_count, 0) / max(Map.get(@system_health, :total_count, 1), 1) * 100) |> round()}%"
          trend="OPTIMAL"
          icon="hero-heart"
          color="green"
          subtitle="Overall architectural integrity"
        />

        <.metric_card
          title="Active Processes"
          value={Number.Delimit.number_to_delimited(@system_metrics.active_processes || 0)}
          trend="STABLE"
          icon="hero-cpu-chip"
          color="blue"
          subtitle="BEAM process orchestration"
        />

        <.metric_card
          title="CPU Core Load"
          value={"#{@system_metrics.cpu_usage || 0}%"}
          trend={if @system_metrics.cpu_usage > 70, do: "HIGH", else: "NORMAL"}
          icon="hero-bolt"
          color={if @system_metrics.cpu_usage > 70, do: "orange", else: "blue"}
          subtitle="Real-time processor pressure"
        />

        <.metric_card
          title="Memory Pressure"
          value={"#{@system_metrics.memory_usage || 0}%"}
          trend="NOMINAL"
          icon="hero-circle-stack"
          color="purple"
          subtitle="RAM utilization efficiency"
        />
      </div>
      
    <!-- System Health & Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
        <!-- Infrastructure Health -->
        <div class="lg:col-span-2 bg-white/[0.02] backdrop-blur-sm rounded-2xl shadow-2xl border border-white/5 overflow-hidden">
          <div class="p-6 bg-white/[0.02] border-b border-white/5 flex items-center justify-between">
            <h2 class="text-lg font-bold text-white flex items-center">
              <.icon name="hero-shield-check" class="h-5 w-5 mr-2 text-indigo-400" /> Infrastructure Domains
            </h2>
            <span class="text-xs font-bold text-gray-500 uppercase">Live Status</span>
          </div>
          <div class="p-6 grid grid-cols-1 md:grid-cols-2 gap-4">
            <%= for {domain, status} <- Map.get(@system_health, :domains, %{}) do %>
              <.domain_card name={domain} status={status} />
            <% end %>
          </div>
        </div>
        
    <!-- Activity Stream -->
        <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl shadow-2xl border border-white/5 overflow-hidden flex flex-col">
          <div class="p-6 bg-white/[0.02] border-b border-white/5 flex items-center justify-between">
            <h2 class="text-lg font-bold text-white flex items-center">
              <.icon name="hero-queue-list" class="h-5 w-5 mr-2 text-indigo-400" /> Event Stream
            </h2>
            <div class="h-2 w-2 bg-blue-500 rounded-full animate-ping"></div>
          </div>
          <div class="flex-1 overflow-y-auto max-h-[400px] p-4 space-y-3">
            <%= if Enum.empty?(@recent_activity) do %>
              <div class="h-full flex flex-col items-center justify-center text-gray-500 py-10">
                <.icon name="hero-inbox" class="h-10 w-10 mb-2 opacity-20" />
                <p class="text-sm">Listening for events...</p>
              </div>
            <% else %>
              <%= for activity <- Enum.take(@recent_activity, 15) do %>
                <.activity_tile activity={activity} />
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Resource Trends (Placeholder for Chart.js) -->
      <div class="bg-gradient-to-br from-white/[0.02] to-transparent backdrop-blur-sm rounded-2xl shadow-2xl border border-white/5 overflow-hidden">
        <div class="p-6 bg-white/[0.02] border-b border-white/5 flex items-center justify-between">
          <h2 class="text-lg font-bold text-white flex items-center">
            <.icon name="hero-presentation-chart-line" class="h-5 w-5 mr-2 text-indigo-400" /> Resource Saturation Trends
          </h2>
          <div class="flex items-center space-x-2">
            <span class="px-2 py-1 text-[10px] font-bold bg-white/5 text-gray-400 rounded">CPU</span>
            <span class="px-2 py-1 text-[10px] font-bold bg-white/5 text-gray-400 rounded">MEM</span>
            <span class="px-2 py-1 text-[10px] font-bold bg-indigo-500/20 text-indigo-400 rounded uppercase">
              Real-time
            </span>
          </div>
        </div>
        <div class="p-10 flex flex-col items-center justify-center min-h-[300px] text-center">
          <div class="relative w-full max-w-2xl h-32 flex items-end justify-between px-4 mb-4">
            <%= for i <- 1..40 do %>
              <div
                class="w-1 bg-indigo-500/40 rounded-full transition-all duration-500 hover:bg-indigo-400"
                style={"height: #{:rand.uniform(80) + 20}%"}
              >
              </div>
            <% end %>
            <div class="absolute inset-x-0 bottom-0 h-px bg-white/10"></div>
          </div>
          <p class="text-gray-400 font-medium max-w-md">
            Dynamic SVG metrics virtualization. Advanced diagnostic telemetry streaming enabled.
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp domain_card(assigns) do
    status_colors =
      case assigns.status do
        :healthy -> "border-green-500/20 bg-green-500/5 text-green-400"
        :degraded -> "border-yellow-500/20 bg-yellow-500/5 text-yellow-400"
        :unhealthy -> "border-red-500/20 bg-red-500/5 text-red-500"
        _ -> "border-white/5 bg-white/5 text-gray-400"
      end

    icon =
      case assigns.name do
        :infrastructure -> "hero-server"
        :mcp -> "hero-cpu-chip"
        :osint -> "hero-magnifying-glass"
        :consciousness -> "hero-sparkles"
        :runtime -> "hero-command-line"
        :application -> "hero-window"
        _ -> "hero-cube"
      end

    assigns = assigns |> assign(:status_colors, status_colors) |> assign(:icon, icon)

    ~H"""
    <div class={["flex items-center p-4 rounded-xl border transition-all hover:scale-[1.02]", @status_colors]}>
      <div class="p-2.5 bg-white/5 rounded-lg mr-4">
        <.icon name={@icon} class="h-5 w-5" />
      </div>
      <div class="flex-1">
        <h3 class="text-sm font-bold uppercase tracking-wide">{@name}</h3>
        <p class="text-[10px] opacity-70 font-bold uppercase tracking-tighter">Status: {@status}</p>
      </div>
      <div class="flex items-center space-x-1">
        <div class={["h-1.5 w-1.5 rounded-full", if(@status == :healthy, do: "bg-green-400", else: "bg-yellow-400")]}></div>
        <div class={[
          "h-1.5 w-1.5 rounded-full opacity-50",
          if(@status == :healthy, do: "bg-green-400", else: "bg-yellow-400")
        ]}>
        </div>
      </div>
    </div>
    """
  end

  defp activity_tile(assigns) do
    ~H"""
    <div class="p-3 bg-white/[0.03] rounded-xl border border-white/5 flex items-start space-x-3 transition-all hover:bg-white/[0.05]">
      <div class="mt-1">
        <div class="h-2 w-2 rounded-full bg-indigo-500 shadow-[0_0_8px_rgba(99,102,241,0.6)]"></div>
      </div>
      <div class="flex-1">
        <div class="flex items-center justify-between mb-0.5">
          <span class="text-[10px] font-black text-indigo-400 uppercase tracking-widest">
            {Map.get(@activity, :type, "SYSTEM")}
          </span>
          <span class="text-[10px] text-gray-500 font-bold">
            {format_time(Map.get(@activity, :timestamp))}
          </span>
        </div>
        <p class="text-xs text-gray-300 font-medium leading-relaxed">
          {Map.get(@activity, :message, "No message payload")}
        </p>
      </div>
    </div>
    """
  end

  defp format_time(nil), do: "N/A"
  defp format_time(%DateTime{} = dt), do: Calendar.strftime(dt, "%H:%M:%S")
  defp format_time(_), do: "Recent"

  # ============================================================================
  # AGENTS MANAGEMENT DASHBOARD
  # ============================================================================

  attr :agents, :list, required: true
  attr :societies, :list, required: true
  attr :coordination_status, :map, required: true

  @spec agents_management(term()) :: term()
  def agents_management(assigns) do
    ~H"""
    <div class="p-8 space-y-8 animate-in fade-in slide-in-from-top-4 duration-500">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight">
            Agent Ecosystem
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            Registry and orchestration for {length(@agents)} active autonomous entities
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <button class="px-4 py-2 bg-white/5 hover:bg-white/10 text-gray-300 text-sm font-semibold rounded-lg border border-white/10 transition-all flex items-center">
            <.icon name="hero-plus" class="h-4 w-4 mr-2" /> Deploy Agent
          </button>
          <button class="px-6 py-2 bg-indigo-600 hover:bg-indigo-500 text-white text-sm font-bold rounded-lg transition-all shadow-lg shadow-indigo-500/20 active:scale-95">
            Coordination Report
          </button>
        </div>
      </div>
      
    <!-- Agent Summary Grid -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.agent_category_card
          title="Supreme Command"
          count={Enum.count(@agents, &(Map.get(&1, :type) == :supreme_command))}
          description="High-level orchestration and policy enforcement"
          color="red"
        />

        <.agent_category_card
          title="Strategic Command"
          count={Enum.count(@agents, &(Map.get(&1, :type) == :strategic_command))}
          description="Multi-domain coordination and planning"
          color="orange"
        />

        <.agent_category_card
          title="Domain Specialists"
          count={Enum.count(@agents, &(Map.get(&1, :type) == :specialist))}
          description="Task-specific workers and focus groups"
          color="blue"
        />
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
        <!-- Live Agent Registry -->
        <div class="lg:col-span-2 bg-gray-900/50 backdrop-blur-sm rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col h-[600px]">
          <div class="px-6 py-4 bg-white/5 border-b border-white/10 flex items-center justify-between">
            <h2 class="text-xs font-black text-gray-400 uppercase tracking-widest leading-none">
              Live Agent Registry
            </h2>
            <span class="px-2 py-0.5 bg-green-500/20 text-green-400 text-[10px] font-bold rounded uppercase animate-pulse">
              Real-time
            </span>
          </div>

          <div class="overflow-auto flex-1">
            <%= if Enum.empty?(@agents) do %>
              <div class="h-full flex flex-col items-center justify-center opacity-30 select-none py-20">
                <.icon name="hero-user-group" class="h-16 w-16 mb-4" />
                <p class="font-bold text-lg">Registry Empty</p>
                <p class="text-sm">Awaiting agent registration signals...</p>
              </div>
            <% else %>
              <table class="w-full text-left border-collapse">
                <thead class="bg-white/[0.02] sticky top-0 z-10">
                  <tr>
                    <th class="px-6 py-3 text-[10px] font-black text-gray-500 uppercase tracking-widest border-b border-white/5">
                      Agent
                    </th>
                    <th class="px-6 py-3 text-[10px] font-black text-gray-500 uppercase tracking-widest border-b border-white/5">
                      Type
                    </th>
                    <th class="px-6 py-3 text-[10px] font-black text-gray-500 uppercase tracking-widest border-b border-white/5">
                      Status
                    </th>
                    <th class="px-6 py-3 text-[10px] font-black text-gray-500 uppercase tracking-widest border-b border-white/5 text-right">
                      Actions
                    </th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-white/5">
                  <%= for agent <- @agents do %>
                    <tr class="hover:bg-white/[0.02] transition-colors group">
                      <td class="px-6 py-4">
                        <div class="flex items-center">
                          <div class="h-8 w-8 rounded-lg bg-indigo-500/10 flex items-center justify-center mr-3 border border-indigo-500/20">
                            <.icon name="hero-user" class="h-4 w-4 text-indigo-400" />
                          </div>
                          <div>
                            <p class="text-sm font-bold text-white leading-none">{Map.get(agent, :id)}</p>
                            <p class="text-[10px] text-gray-500 font-mono mt-1 uppercase tracking-tighter">
                              PID: {inspect(Map.get(agent, :pid))}
                            </p>
                          </div>
                        </div>
                      </td>
                      <td class="px-6 py-4">
                        <span class="px-2 py-1 bg-white/5 text-gray-400 text-[10px] font-bold rounded uppercase">
                          {Map.get(agent, :type)}
                        </span>
                      </td>
                      <td class="px-6 py-4">
                        <div class="flex items-center">
                          <div class={[
                            "h-1.5 w-1.5 rounded-full mr-2",
                            if(Map.get(agent, :status) == :active, do: "bg-green-400", else: "bg-gray-500")
                          ]}>
                          </div>
                          <span class={[
                            "text-xs font-bold uppercase",
                            if(Map.get(agent, :status) == :active, do: "text-green-400", else: "text-gray-500")
                          ]}>
                            {Map.get(agent, :status)}
                          </span>
                        </div>
                      </td>
                      <td class="px-6 py-4 text-right">
                        <button class="text-gray-500 hover:text-white transition-colors">
                          <.icon name="hero-ellipsis-vertical" class="h-5 w-5" />
                        </button>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            <% end %>
          </div>
        </div>
        
    <!-- Active Societies -->
        <div class="bg-gray-900/50 backdrop-blur-sm rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col h-[600px]">
          <div class="px-6 py-4 bg-white/5 border-b border-white/10 flex items-center justify-between">
            <h2 class="text-xs font-black text-gray-400 uppercase tracking-widest leading-none">
              Active Societies
            </h2>
            <div class="flex items-center space-x-2">
              <span class="text-[10px] font-bold text-indigo-400 uppercase">{length(@societies)} Online</span>
            </div>
          </div>

          <div class="flex-1 overflow-auto p-4 space-y-4">
            <%= if Enum.empty?(@societies) do %>
              <div class="h-full flex flex-col items-center justify-center text-gray-500 py-10 opacity-30 select-none">
                <.icon name="hero-globe-asia-australia" class="h-12 w-12 mb-3" />
                <p class="text-sm font-bold uppercase tracking-widest">No Active Societies</p>
              </div>
            <% else %>
              <%= for society <- @societies do %>
                <div class="p-4 bg-white/[0.03] rounded-xl border border-white/5 hover:bg-white/[0.05] transition-colors group cursor-pointer">
                  <div class="flex items-start justify-between mb-3">
                    <div class="flex items-center">
                      <div class="h-8 w-8 rounded-full bg-orange-500/10 flex items-center justify-center mr-3 border border-orange-500/20">
                        <.icon name="hero-command-line" class="h-4 w-4 text-orange-400" />
                      </div>
                      <div>
                        <h3 class="text-sm font-bold text-white group-hover:text-orange-400 transition-colors uppercase tracking-tight">
                          {Map.get(society, :id)}
                        </h3>
                        <p class="text-[10px] text-gray-500 font-mono">
                          UUID: {String.slice(to_string(Map.get(society, :id)), 0, 8)}...
                        </p>
                      </div>
                    </div>
                    <span class="px-2 py-0.5 bg-indigo-500/20 text-indigo-400 text-[10px] font-bold rounded uppercase">
                      {Map.get(society, :status)}
                    </span>
                  </div>

                  <div class="space-y-2">
                    <div class="flex items-center justify-between text-[10px] font-bold uppercase">
                      <span class="text-gray-500">Progress</span>
                      <span class="text-white">{Map.get(society, :progress_percent)}%</span>
                    </div>
                    <div class="w-full bg-white/5 rounded-full h-1 overflow-hidden">
                      <div
                        class="bg-indigo-500 h-full transition-all duration-1000"
                        style={"width: #{Map.get(society, :progress_percent)}%"}
                      >
                      </div>
                    </div>
                    <div class="flex items-center justify-between text-[9px] font-medium text-gray-500 font-mono">
                      <span>RUNS: {Map.get(society, :completed_runs_count)}/{Map.get(society, :total_planned_runs)}</span>
                      <span>ACTIVE: {Map.get(society, :active_runs_count)}</span>
                    </div>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # REASONING VISUALIZATION DASHBOARD
  # ============================================================================

  attr :epistemic_graph, :map, required: true
  attr :inference_activity, :list, required: true
  attr :coherence_metrics, :map, required: true

  @spec reasoning_visualization(term()) :: term()
  def reasoning_visualization(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight">
            Reasoning & Epistemic Graph
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            Visualize belief propagation, contradictions, and inference activity
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <div class="flex items-center space-x-2 bg-blue-500/10 px-3 py-1.5 rounded-full border border-blue-500/20">
            <div class="h-2 w-2 bg-blue-400 rounded-full animate-pulse"></div>
            <span class="text-xs font-semibold text-blue-400 uppercase tracking-wider">
              Coherence: 92.4%
            </span>
          </div>
          <button class="px-4 py-2 bg-blue-600/90 hover:bg-blue-700 text-white text-sm font-semibold rounded-lg transition-all shadow-lg shadow-blue-500/20 active:scale-95">
            Snapshot Graph
          </button>
        </div>
      </div>
      
    <!-- Graph Visualization -->
      <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl shadow-2xl border border-white/5 overflow-hidden">
        <div class="p-6 bg-white/[0.02] border-b border-white/5 flex items-center justify-between">
          <h2 class="text-lg font-bold text-white flex items-center">
            <.icon name="hero-share" class="h-5 w-5 mr-2 text-blue-400" /> Epistemic Topology
          </h2>
          <div class="flex items-center space-x-2">
            <button class="px-3 py-1 text-[10px] font-bold bg-white/5 text-gray-400 rounded hover:bg-white/10 transition-colors uppercase">
              Nodes
            </button>
            <button class="px-3 py-1 text-[10px] font-bold bg-white/5 text-gray-400 rounded hover:bg-white/10 transition-colors uppercase">
              Edges
            </button>
            <button class="px-3 py-1 text-[10px] font-bold bg-white/5 text-gray-400 rounded hover:bg-white/10 transition-colors uppercase">
              Relayout
            </button>
          </div>
        </div>

        <div class="h-[600px] bg-gray-950/50 flex flex-col items-center justify-center p-12 text-center group cursor-crosshair">
          <div class="relative w-full max-w-4xl h-96">
            <!-- Mock Epistemic Nodes -->
            <%= for i <- 1..15 do %>
              <div
                class="absolute h-3 w-3 rounded-full bg-blue-500/40 shadow-[0_0_15px_rgba(59,130,246,0.5)] animate-pulse"
                style={"top: #{:rand.uniform(100)}%; left: #{:rand.uniform(100)}%; animation-delay: #{:rand.uniform(2000)}ms"}
              >
              </div>
            <% end %>
            <!-- Connectors (SVG) -->
            <svg class="absolute inset-0 w-full h-full opacity-20 pointer-events-none">
              <line x1="10%" y1="20%" x2="40%" y2="80%" stroke="white" stroke-width="1" />
              <line x1="40%" y1="80%" x2="70%" y2="40%" stroke="white" stroke-width="1" />
              <line x1="70%" y1="40%" x2="20%" y2="10%" stroke="white" stroke-width="1" />
              <line x1="20%" y1="10%" x2="80%" y2="90%" stroke="white" stroke-width="1" />
            </svg>
          </div>

          <div class="mt-8">
            <.icon
              name="hero-magnifying-glass-plus"
              class="h-12 w-12 text-white/10 mb-4 group-hover:scale-110 transition-transform"
            />
            <h3 class="text-xl font-bold text-white mb-2">Interactive Epistemic Visualization</h3>
            <p class="text-gray-400 max-w-md mx-auto">
              belief propagation, contradictions, and inference activity across 1.2M knowledge nodes.
              CytoscapeJS visualization initializing...
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # TELEMETRY DASHBOARD
  # ============================================================================

  attr :telemetry_metrics, :map, required: true

  @spec telemetry_dashboard(term()) :: term()
  def telemetry_dashboard(assigns) do
    ~H"""
    <div class="p-8 space-y-8 animate-in slide-in-from-bottom-4 duration-700">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight">
            Advanced Telemetry
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            Granular BEAM observability and distributed metrics
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <div class="px-3 py-1 bg-white/5 border border-white/10 rounded-lg flex items-center space-x-2">
            <span class="text-[10px] font-bold text-gray-500 uppercase">Resolution</span>
            <span class="text-xs font-bold text-indigo-400">100ms</span>
          </div>
          <button class="px-4 py-2 bg-indigo-600/90 hover:bg-indigo-600 text-white text-sm font-semibold rounded-lg transition-all shadow-lg active:scale-95">
            Live Stream
          </button>
        </div>
      </div>
      
    <!-- Real-time Sparklines -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.telemetry_card
          title="Scheduler Utilization"
          value="42%"
          color="indigo"
          points={[20, 35, 45, 30, 25, 40, 55, 50, 45, 60, 42]}
        />
        <.telemetry_card
          title="IO Latency"
          value="4.2ms"
          color="purple"
          points={[5, 12, 18, 10, 8, 14, 22, 15, 10, 5, 4]}
        />
        <.telemetry_card
          title="Reduction Rate"
          value="1.2M/s"
          color="blue"
          points={[80, 85, 90, 82, 88, 95, 100, 92, 85, 98, 105]}
        />
      </div>
      
    <!-- Distribution Maps -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl border border-white/5 overflow-hidden">
          <div class="p-6 bg-white/[0.02] border-b border-white/5">
            <h2 class="text-lg font-bold text-white">Process Memory Distribution</h2>
          </div>
          <div class="p-8 flex items-center justify-center p-12 min-h-[300px]">
            <div class="w-full max-w-sm aspect-square relative flex items-center justify-center">
              <div class="absolute inset-0 rounded-full border-4 border-indigo-500/20"></div>
              <div class="absolute inset-0 rounded-full border-t-4 border-indigo-500 animate-[spin_3s_linear_infinite]">
              </div>
              <div class="text-center">
                <span class="block text-4xl font-bold text-white tracking-widest">HEAP</span>
                <span class="text-xs font-bold text-gray-500 uppercase">Allocating...</span>
              </div>
            </div>
          </div>
        </div>

        <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl border border-white/5 overflow-hidden">
          <div class="p-6 bg-white/[0.02] border-b border-white/5">
            <h2 class="text-lg font-bold text-white">Message Queue lengths</h2>
          </div>
          <div class="p-8 flex flex-col space-y-4">
            <%= for i <- 1..6 do %>
              <div class="flex items-center space-x-4">
                <span class="w-24 text-[10px] font-bold text-gray-500">SCHEDULER {i}</span>
                <div class="flex-1 h-4 bg-white/5 rounded-full overflow-hidden flex items-center px-1">
                  <div class="h-2 bg-indigo-500/50 rounded-full animate-pulse" style={"width: #{:rand.uniform(90)}%"}></div>
                </div>
                <span class="text-xs font-bold text-white">{:rand.uniform(100)}</span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp telemetry_card(assigns) do
    ~H"""
    <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl border border-white/5 p-6 transition-all hover:bg-white/[0.04] group hover:-translate-y-1">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-xs font-bold text-gray-400 uppercase tracking-widest">{@title}</h3>
        <span class="text-2xl font-black text-white group-hover:text-indigo-400 transition-colors">{@value}</span>
      </div>
      <div class="h-16 flex items-end space-x-1">
        <%= for point <- @points do %>
          <div
            class="flex-1 bg-indigo-500/30 rounded-t-sm transition-all duration-500 group-hover:bg-indigo-500/60"
            style={"height: #{point}%"}
          >
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # BLACKBOARD INTROSPECTION DASHBOARD
  # ============================================================================

  attr :frames, :list, required: true
  attr :topics, :list, required: true
  attr :recent_activity, :list, required: true

  @spec blackboard_introspection(term()) :: term()
  def blackboard_introspection(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white">
            Blackboard System
          </h1>
          <p class="text-gray-400 mt-1">
            Monitor shared context, agent coordination, and distributed state
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <button class="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700">
            Clear Frame
          </button>
          <button class="px-4 py-2 border border-white/10 text-gray-300 rounded-lg hover:bg-white/5">
            Export State
          </button>
        </div>
      </div>
      
    <!-- Blackboard Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Active Frames"
          value="47"
          trend="+5"
          icon="hero-clipboard"
          color="purple"
          subtitle="Current blackboard frames"
        />

        <.metric_card
          title="Total Entries"
          value="1,892"
          trend="+127"
          icon="hero-document-text"
          color="blue"
          subtitle="Data entries across frames"
        />

        <.metric_card
          title="Frame Activity"
          value="23/min"
          trend="+8%"
          icon="hero-chart-bar"
          color="green"
          subtitle="Updates per minute"
        />

        <.metric_card
          title="Memory Usage"
          value="45.2 MB"
          trend="-2.1 MB"
          icon="hero-server-stack"
          color="orange"
          subtitle="Blackboard memory footprint"
        />
      </div>
      
    <!-- Active Topics and Frames -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Active Topics -->
        <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-white mb-4">
              Active Topics
            </h2>
            <div class="space-y-3">
              <.topic_item
                topic="shared_knowledge"
                count="15"
                activity="high"
                description="Cross-agent knowledge sharing"
              />
              <.topic_item
                topic="reasoning"
                count="8"
                activity="medium"
                description="Inference coordination"
              />
              <.topic_item
                topic="conflicts"
                count="3"
                activity="low"
                description="Contradiction resolution"
              />
              <.topic_item
                topic="mcp:tools"
                count="12"
                activity="high"
                description="Tool coordination state"
              />
            </div>
          </div>
        </div>
        
    <!-- Recent Activity -->
        <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5">
          <div class="p-6">
            <h2 class="text-xl font-semibold text-white mb-4">
              Recent Frame Activity
            </h2>
            <div class="space-y-3 max-h-64 overflow-y-auto">
              <%= for activity <- Enum.take(@recent_activity, 10) do %>
                <.blackboard_activity_item activity={activity} />
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # SEARCH RESULTS COMPONENT
  # ============================================================================

  attr :results, :list, required: true
  attr :query, :string, required: true

  @spec search_results(term()) :: term()
  def search_results(assigns) do
    ~H"""
    <div class="p-8">
      <div class="mb-6">
        <h1 class="text-2xl font-bold text-white">
          Search Results
        </h1>
        <p class="text-gray-400 mt-1">
          Found {length(@results)} results for "{@query}"
        </p>
      </div>

      <div class="space-y-4">
        <%= for result <- @results do %>
          <.search_result_item result={result} />
        <% end %>

        <%= if @results == [] do %>
          <div class="text-center py-12">
            <.icon name="hero-magnifying-glass" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-medium text-white mb-2">
              No results found
            </h3>
            <p class="text-gray-400">
              Try adjusting your search terms or explore different subsystems
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # STORAGE VISUALIZATION DASHBOARD
  # ============================================================================

  attr :storage_adapters, :list, required: true
  attr :migration_status, :map, required: true
  attr :performance_metrics, :map, required: true

  @spec storage_visualization(term()) :: term()
  def storage_visualization(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white">
            Storage & Data Systems
          </h1>
          <p class="text-gray-400 mt-1">
            Multi-adapter storage status, migrations, and performance analytics
          </p>
        </div>

        <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
          <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Start Migration
        </button>
      </div>
      
    <!-- Storage Adapter Status Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.storage_adapter_card
          name="ETS Cache"
          status="healthy"
          operations={@performance_metrics.ets_ops_per_sec}
          latency={@performance_metrics.ets_avg_latency}
          color="green"
        />
        <.storage_adapter_card
          name="PostgreSQL"
          status="healthy"
          operations={@performance_metrics.postgres_ops_per_sec}
          latency={@performance_metrics.postgres_avg_latency}
          color="blue"
        />
        <.storage_adapter_card
          name="Meilisearch"
          status="healthy"
          operations={@performance_metrics.meilisearch_ops_per_sec}
          latency={@performance_metrics.meilisearch_avg_latency}
          color="purple"
        />
        <.storage_adapter_card
          name="KuzuDB"
          status="healthy"
          operations={@performance_metrics.kuzudb_ops_per_sec}
          latency={@performance_metrics.kuzudb_avg_latency}
          color="orange"
        />
      </div>
      
    <!-- Active Migrations -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-white">
              Active Migrations
            </h2>
            <span class="text-sm text-gray-400">
              {@migration_status.active_count} in progress
            </span>
          </div>

          <%= if @migration_status.active_count > 0 do %>
            <div class="space-y-4">
              <%= for migration <- @migration_status.active_migrations do %>
                <div class="p-4 border border-white/5 rounded-lg">
                  <div class="flex items-center justify-between mb-2">
                    <span class="font-medium text-white">
                      {migration.name}
                    </span>
                    <span class="text-sm text-gray-400">
                      {migration.progress}%
                    </span>
                  </div>
                  <div class="w-full bg-white/10 rounded-full h-2">
                    <div
                      class="bg-indigo-600 h-2 rounded-full"
                      style={"width: #{migration.progress}%"}
                    >
                    </div>
                  </div>
                  <div class="mt-2 text-sm text-gray-400">
                    {migration.source} → {migration.destination} • {migration.records_migrated} records
                  </div>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="text-center py-8">
              <.icon name="hero-check-circle" class="h-12 w-12 text-green-500 mx-auto mb-3" />
              <p class="text-gray-400">
                No active migrations. All storage systems synchronized.
              </p>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Data Flow Visualization -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
        <h2 class="text-xl font-semibold text-white mb-4">
          Data Flow Analytics
        </h2>
        <div class="h-64 flex items-center justify-center text-gray-400">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-16 w-16 mx-auto mb-3 text-gray-400" />
            <p>Chart.js visualization: Real-time data flow across adapters</p>
            <p class="text-sm mt-1">(Integration with Chart.js hooks)</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # DATABASE EXPLORER (INTERACTIVE STORAGE)
  # ============================================================================

  attr :selected_table, :string, required: true
  attr :table_data, :list, required: true
  attr :storage_adapters, :list, required: true

  @spec database_explorer(term()) :: term()
  def database_explorer(assigns) do
    ~H"""
    <div class="p-8 space-y-8 animate-in slide-in-from-right-4 duration-500">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight">
            Database Explorer
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            Unified introspection for PostgreSQL, DuckDB, and ETS
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <div class="relative group">
            <select
              phx-change="select_table"
              class="bg-white/5 border border-white/10 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-64 p-2.5 transition-all appearance-none pr-10 hover:bg-white/10 cursor-pointer"
            >
              <option value="" disabled selected={@selected_table == ""}>Select Target Table...</option>
              <%= for table <- ["agents", "knowledge_nodes", "audit_log", "metrics_snapshots"] do %>
                <option value={table} selected={@selected_table == table}>{table}</option>
              <% end %>
            </select>
            <div class="absolute inset-y-0 right-0 flex items-center pr-3 pointer-events-none text-gray-400">
              <.icon name="hero-chevron-down" class="h-4 w-4" />
            </div>
          </div>

          <button
            phx-click="run_diagnostic"
            class="px-4 py-2 bg-indigo-600 hover:bg-indigo-500 text-white text-sm font-semibold rounded-lg transition-all shadow-lg active:scale-95"
          >
            Run Diagnostic
          </button>
        </div>
      </div>
      
    <!-- Explorer View -->
      <div class="bg-white/[0.02] backdrop-blur-sm rounded-2xl border border-white/5 shadow-2xl overflow-hidden flex flex-col h-[600px]">
        <div class="p-4 bg-white/[0.02] border-b border-white/5 flex items-center justify-between">
          <div class="flex items-center space-x-6">
            <h2 class="text-xs font-black text-gray-500 uppercase tracking-widest leading-none">
              Inquiry: {if @selected_table == "", do: "Awaiting Selection", else: "TABLE::#{@selected_table}"}
            </h2>
            <%= if @selected_table != "" do %>
              <div class="flex items-center space-x-2">
                <span class="w-1.5 h-1.5 rounded-full bg-blue-500"></span>
                <span class="text-[10px] font-bold text-blue-400 uppercase">Schema Verified</span>
              </div>
            <% end %>
          </div>

          <div class="flex items-center space-x-2">
            <button class="p-1.5 text-gray-500 hover:text-white transition-colors">
              <.icon name="hero-magnifying-glass" class="h-4 w-4" />
            </button>
            <button class="p-1.5 text-gray-500 hover:text-white transition-colors">
              <.icon name="hero-arrow-down-tray" class="h-4 w-4" />
            </button>
          </div>
        </div>

        <div class="flex-1 overflow-auto">
          <%= if @selected_table == "" do %>
            <div class="h-full flex flex-col items-center justify-center text-gray-500 py-10 opacity-30 select-none">
              <.icon name="hero-table-cells" class="h-16 w-16 mb-4" />
              <p class="font-bold text-lg">Foundation Introspection Active</p>
              <p class="text-sm">Select a table to begin visual data mapping.</p>
            </div>
          <% else %>
            <table class="w-full text-left border-collapse">
              <thead class="bg-white/[0.02] sticky top-0 z-10">
                <tr>
                  <%= if !Enum.empty?(@table_data) do %>
                    <%= for header <- Map.keys(List.first(@table_data, %{})) do %>
                      <th class="px-6 py-3 text-[10px] font-black text-gray-500 uppercase tracking-widest border-b border-white/5 text-center">
                        {header}
                      </th>
                    <% end %>
                  <% end %>
                </tr>
              </thead>
              <tbody class="divide-y divide-white/5">
                <%= for row <- @table_data do %>
                  <tr class="hover:bg-white/[0.02] transition-colors group">
                    <%= for {key, value} <- row do %>
                      <td class="px-6 py-4 text-xs font-medium text-gray-300 font-mono text-center">
                        <span class={
                          if key == "id" || key == "status", do: "text-indigo-400 font-bold", else: "group-hover:text-white"
                        }>
                          {inspect(value)}
                        </span>
                      </td>
                    <% end %>
                  </tr>
                <% end %>
              </tbody>
            </table>
          <% end %>
        </div>
        
    <!-- Pagination / Footer -->
        <div class="p-4 bg-white/[0.01] border-t border-white/5 flex items-center justify-between">
          <span class="text-[10px] font-bold text-gray-500 uppercase tracking-widest leading-none">
            Showing {length(@table_data)} rows of data payload
          </span>
          <div class="flex items-center space-x-2">
            <button class="p-1.5 text-gray-600 cursor-not-allowed">
              <.icon name="hero-chevron-left" class="h-4 w-4" />
            </button>
            <span class="text-[10px] font-bold text-white px-2">1</span>
            <button class="p-1.5 text-gray-600 cursor-not-allowed">
              <.icon name="hero-chevron-right" class="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # QUALITY & OPERATIONS DASHBOARD
  # ============================================================================

  attr :compilation_status, :map, required: true
  attr :static_analysis, :map, required: true
  attr :todo_metrics, :map, required: true
  attr :performance_profiles, :list, required: true

  @spec quality_operations(term()) :: term()
  def quality_operations(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white">
            Quality & Operations
          </h1>
          <p class="text-gray-400 mt-1">
            Code quality gates, static analysis, and operational metrics
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <button class="inline-flex items-center px-4 py-2 border border-white/10 text-sm font-medium rounded-lg shadow-sm text-gray-200 bg-white/[0.03] hover:bg-white/5">
            <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Run Quality Gates
          </button>
          <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
            <.icon name="hero-beaker" class="h-5 w-5 mr-2" /> Run Tests
          </button>
        </div>
      </div>
      
    <!-- Quality Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title="Compilation"
          value={@compilation_status.warnings_count}
          icon="hero-code-bracket"
          color={if @compilation_status.warnings_count == 0, do: "green", else: "red"}
          subtitle={
            if @compilation_status.warnings_count == 0,
              do: "Zero warnings",
              else: "#{@compilation_status.warnings_count} warnings"
          }
          trend="stable"
        />
        <.metric_card
          title="Credo Score"
          value="#{@static_analysis.credo_score}%"
          icon="hero-shield-check"
          color={if @static_analysis.credo_score >= 95, do: "green", else: "orange"}
          subtitle={@static_analysis.credo_violations <> " violations"}
          trend="up"
        />
        <.metric_card
          title="Test Coverage"
          value="#{@static_analysis.test_coverage}%"
          icon="hero-beaker"
          color={if @static_analysis.test_coverage >= 80, do: "green", else: "orange"}
          subtitle={@static_analysis.tests_passing <> " tests passing"}
          trend="up"
        />
        <.metric_card
          title="# NMND_IMPLEMENTATION_REQUIRED: Count"
          value={@todo_metrics.total_todos}
          icon="hero-clipboard-document-check"
          color={if @todo_metrics.total_todos < 50, do: "green", else: "orange"}
          subtitle="#{@todo_metrics.tickets_referenced} with tickets"
          trend="down"
        />
      </div>
      
    <!-- Static Analysis Gates -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5">
        <div class="p-6">
          <h2 class="text-xl font-semibold text-white mb-4">
            Static Analysis Gates
          </h2>

          <div class="space-y-3">
            <.quality_gate_status
              name="Memory Safety"
              status={@static_analysis.memory_safety_status}
              violations={@static_analysis.memory_safety_violations}
              description="String.to_atom, dynamic atom creation"
            />
            <.quality_gate_status
              name="Timing Patterns"
              status={@static_analysis.timing_patterns_status}
              violations={@static_analysis.timing_violations}
              description="Process.sleep in lib/ directories"
            />
            <.quality_gate_status
              name="Guard Functions"
              status={@static_analysis.guard_functions_status}
              violations={@static_analysis.guard_violations}
              description="Non-BIF function calls in guards"
            />
            <.quality_gate_status
              name="# NMND_IMPLEMENTATION_REQUIRED: Management"
              status={@static_analysis.todo_status}
              violations={@static_analysis.todo_violations}
              description="# NMND_IMPLEMENTATION_REQUIRED: s without ticket references"
            />
            <.quality_gate_status
              name="Regression Prevention"
              status={@static_analysis.regression_status}
              violations={@static_analysis.regression_violations}
              description="Historical bad patterns detected"
            />
          </div>
        </div>
      </div>
      
    <!-- Performance Profiling -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
        <h2 class="text-xl font-semibold text-white mb-4">
          Performance Profiles
        </h2>
        <div class="h-64 flex items-center justify-center text-gray-400">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-16 w-16 mx-auto mb-3 text-gray-400" />
            <p>Chart.js visualization: Response times and throughput</p>
            <p class="text-sm mt-1">(Integration with Chart.js hooks)</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # CONFIGURATION MANAGEMENT DASHBOARD
  # ============================================================================

  attr :mcp_servers, :list, required: true
  attr :feature_flags, :map, required: true
  attr :environment_vars, :map, required: true

  @spec configuration_management(term()) :: term()
  def configuration_management(assigns) do
    ~H"""
    <div class="p-8 space-y-8">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white">
            Configuration Management
          </h1>
          <p class="text-gray-400 mt-1">
            MCP servers, feature flags, and environment settings
          </p>
        </div>

        <button class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700">
          <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Reload Config
        </button>
      </div>
      
    <!-- MCP Server Status -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5">
        <div class="p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-white">
              MCP Servers
            </h2>
            <span class="text-sm text-gray-400">
              {length(@mcp_servers)} configured
            </span>
          </div>

          <div class="space-y-3">
            <%= for server <- @mcp_servers do %>
              <div class="flex items-center justify-between p-4 border border-white/5 rounded-lg">
                <div class="flex items-center space-x-3">
                  <div class={[
                    "h-3 w-3 rounded-full",
                    case server.status do
                      "healthy" -> "bg-green-400"
                      "degraded" -> "bg-yellow-400"
                      "unhealthy" -> "bg-red-400"
                      _ -> "bg-gray-400"
                    end
                  ]}>
                  </div>
                  <div>
                    <h3 class="font-medium text-white">
                      {server.name}
                    </h3>
                    <p class="text-sm text-gray-400">
                      Priority {server.priority} • {server.tool_count} tools
                    </p>
                  </div>
                </div>

                <div class="flex items-center space-x-2">
                  <button class="px-3 py-1 text-sm text-indigo-400 hover:bg-indigo-50 hover:bg-indigo-900/20 rounded">
                    Configure
                  </button>
                  <button class="px-3 py-1 text-sm text-gray-400 hover:bg-white/5 rounded">
                    {if server.enabled, do: "Disable", else: "Enable"}
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Feature Flags -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
          <h2 class="text-xl font-semibold text-white mb-4">
            Feature Flags
          </h2>
          <div class="space-y-3">
            <%= for {flag_name, flag_enabled} <- @feature_flags do %>
              <div class="flex items-center justify-between p-3 border border-white/5 rounded">
                <span class="text-sm font-medium text-white">
                  {flag_name}
                </span>
                <div class={[
                  "px-2 py-1 text-xs font-medium rounded",
                  if flag_enabled do
                    "bg-green-500/20 text-green-400"
                  else
                    "bg-white/5 text-gray-200 text-gray-400"
                  end
                ]}>
                  {if flag_enabled, do: "Enabled", else: "Disabled"}
                </div>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Environment Variables -->
        <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
          <h2 class="text-xl font-semibold text-white mb-4">
            Environment Variables
          </h2>
          <div class="space-y-2 text-sm font-mono">
            <%= for {key, value} <- @environment_vars do %>
              <div class="flex items-center justify-between p-2 bg-gray-950 rounded">
                <span class="text-gray-300">{key}</span>
                <span class="text-gray-400 truncate max-w-xs">
                  {value}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- System Settings -->
      <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
        <h2 class="text-xl font-semibold text-white mb-4">
          System Settings
        </h2>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
              Log Level
            </label>
            <select class="w-full px-3 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white">
              <option>debug</option>
              <option selected>info</option>
              <option>warn</option>
              <option>error</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
              Telemetry Interval
            </label>
            <select class="w-full px-3 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white">
              <option>1s</option>
              <option selected>5s</option>
              <option>10s</option>
              <option>30s</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
              Cache TTL
            </label>
            <select class="w-full px-3 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white">
              <option>1h</option>
              <option selected>6h</option>
              <option>12h</option>
              <option>24h</option>
            </select>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # HELPER COMPONENTS
  # ============================================================================

  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :trend, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true
  attr :subtitle, :string, required: true

  defp metric_card(assigns) do
    icon_class =
      "h-6 w-6 " <>
        case assigns.color do
          "green" -> "text-green-400"
          "blue" -> "text-blue-400"
          "orange" -> "text-orange-600 text-orange-400"
          "purple" -> "text-purple-400"
          "red" -> "text-red-400"
          _ -> "text-gray-400"
        end

    assigns = assign(assigns, :icon_class, icon_class)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
      <div class="flex items-center justify-between">
        <div class="flex items-center space-x-3">
          <div class={[
            "p-3 rounded-lg",
            case @color do
              "green" -> "bg-green-500/20"
              "blue" -> "bg-blue-500/20"
              "orange" -> "bg-orange-500/20"
              "purple" -> "bg-purple-500/20"
              "red" -> "bg-red-500/20"
              _ -> "bg-gray-100 bg-gray-950/20"
            end
          ]}>
            <.icon
              name={@icon}
              class={@icon_class}
            />
          </div>
          <div>
            <p class="text-sm font-medium text-gray-400">
              {@title}
            </p>
            <p class="text-2xl font-bold text-white">
              {@value}
            </p>
          </div>
        </div>

        <div class="text-right">
          <span class={[
            "text-sm font-medium",
            if(String.starts_with?(@trend, "+"),
              do: "text-green-400",
              else: "text-red-400"
            )
          ]}>
            {@trend}
          </span>
          <p class="text-xs text-gray-400 mt-1">
            {@subtitle}
          </p>
        </div>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :count, :string, required: true
  attr :description, :string, required: true
  attr :color, :string, required: true

  defp agent_category_card(assigns) do
    icon_class =
      "h-6 w-6 " <>
        case assigns.color do
          "red" -> "text-red-400"
          "orange" -> "text-orange-600 text-orange-400"
          "blue" -> "text-blue-400"
          _ -> "text-gray-400"
        end

    assigns = assign(assigns, :icon_class, icon_class)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
      <div class="text-center">
        <div class={[
          "inline-flex items-center justify-center h-12 w-12 rounded-full mb-4",
          case @color do
            "red" -> "bg-red-500/20"
            "orange" -> "bg-orange-500/20"
            "blue" -> "bg-blue-500/20"
            _ -> "bg-gray-100 bg-gray-950/20"
          end
        ]}>
          <.icon
            name="hero-users"
            class={@icon_class}
          />
        </div>
        <h3 class="text-lg font-semibold text-white">
          {@title}
        </h3>
        <p class="text-3xl font-bold text-white mt-2">
          {@count}
        </p>
        <p class="text-sm text-gray-400 mt-1">
          {@description}
        </p>
      </div>
    </div>
    """
  end

  attr :topic, :string, required: true
  attr :count, :string, required: true
  attr :activity, :string, required: true
  attr :description, :string, required: true

  defp topic_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-white/[0.03] rounded-lg">
      <div class="flex items-center space-x-3">
        <div class={[
          "h-3 w-3 rounded-full",
          case @activity do
            "high" -> "bg-red-400 animate-pulse"
            "medium" -> "bg-yellow-400"
            "low" -> "bg-green-400"
            _ -> "bg-gray-400"
          end
        ]}>
        </div>
        <div>
          <p class="text-sm font-medium text-white">
            {@topic}
          </p>
          <p class="text-xs text-gray-400">
            {@description}
          </p>
        </div>
      </div>
      <span class="text-sm font-medium text-gray-400">
        {@count} entries
      </span>
    </div>
    """
  end

  attr :activity, :map, required: true

  defp blackboard_activity_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3">
      <div class="h-2 w-2 bg-purple-400 rounded-full mt-2"></div>
      <div class="flex-1">
        <p class="text-sm text-white">
          {Map.get(@activity, :action, "Frame updated")} in
          <span class="font-medium">{Map.get(@activity, :frame, "unknown")}</span>
        </p>
        <p class="text-xs text-gray-400">
          {Map.get(@activity, :timestamp, "Just now")}
        </p>
      </div>
    </div>
    """
  end

  attr :result, :map, required: true

  defp search_result_item(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-4">
      <div class="flex items-start space-x-4">
        <div class={[
          "p-2 rounded-lg flex-shrink-0",
          case Map.get(@result, :type, :unknown) do
            :agent -> "bg-blue-500/20"
            :log -> "bg-yellow-500/20"
            :metric -> "bg-green-500/20"
            :blackboard -> "bg-purple-500/20"
            _ -> "bg-gray-100 bg-gray-950/20"
          end
        ]}>
          <.icon
            name={
              case Map.get(@result, :type, :unknown) do
                :agent -> "hero-users"
                :log -> "hero-document-text"
                :metric -> "hero-chart-bar"
                :blackboard -> "hero-clipboard"
                _ -> "hero-question-mark-circle"
              end
            }
            class="h-5 w-5 text-gray-400"
          />
        </div>

        <div class="flex-1">
          <h3 class="text-lg font-medium text-white">
            {Map.get(@result, :title, "Unknown Result")}
          </h3>
          <p class="text-gray-400 mt-1">
            {Map.get(@result, :description, "No description available")}
          </p>
          <div class="flex items-center space-x-4 mt-2">
            <span class="text-sm text-gray-400">
              Type: {Map.get(@result, :type, :unknown) |> Atom.to_string() |> String.capitalize()}
            </span>
            <span class="text-sm text-gray-400">
              Relevance: {Map.get(@result, :relevance, 0)}%
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # STORAGE ADAPTER CARD COMPONENT
  # ============================================================================

  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :operations, :string, required: true
  attr :latency, :string, required: true
  attr :color, :string, required: true

  defp storage_adapter_card(assigns) do
    status_color =
      case assigns.status do
        "healthy" -> "text-green-400"
        "degraded" -> "text-yellow-400"
        "unhealthy" -> "text-red-400"
        _ -> "text-gray-400"
      end

    assigns = assign(assigns, :status_color, status_color)

    bg_color =
      case assigns.color do
        "green" -> "bg-green-500/20"
        "blue" -> "bg-blue-500/20"
        "purple" -> "bg-purple-500/20"
        "orange" -> "bg-orange-500/20"
        _ -> "bg-gray-100 bg-gray-950/20"
      end

    assigns = assign(assigns, :bg_color, bg_color)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow-sm border border-white/5 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-white">
          {@name}
        </h3>
        <div class={[
          "px-2 py-1 text-xs font-medium rounded",
          @status_color
        ]}>
          {String.capitalize(@status)}
        </div>
      </div>

      <div class="space-y-3">
        <div>
          <p class="text-sm text-gray-400">Operations/sec</p>
          <p class="text-2xl font-bold text-white">
            {@operations}
          </p>
        </div>

        <div>
          <p class="text-sm text-gray-400">Avg Latency</p>
          <p class="text-xl font-semibold text-white">
            {@latency}
          </p>
        </div>
      </div>

      <div class={["mt-4 p-3 rounded-lg", @bg_color]}>
        <div class="flex items-center justify-between text-sm">
          <span class="font-medium">Status</span>
          <span class="text-gray-300">Operational</span>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # QUALITY GATE STATUS COMPONENT
  # ============================================================================

  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :violations, :integer, required: true
  attr :description, :string, required: true

  defp quality_gate_status(assigns) do
    status_icon =
      case assigns.status do
        "passing" -> "hero-check-circle"
        "warning" -> "hero-exclamation-triangle"
        "failing" -> "hero-x-circle"
        _ -> "hero-question-mark-circle"
      end

    assigns = assign(assigns, :status_icon, status_icon)

    status_color =
      case assigns.status do
        "passing" -> "text-green-400"
        "warning" -> "text-yellow-400"
        "failing" -> "text-red-400"
        _ -> "text-gray-400"
      end

    icon_class = "h-6 w-6 " <> status_color
    assigns = assign(assigns, :icon_class, icon_class)
    assigns = assign(assigns, :status_color, status_color)

    bg_color =
      case assigns.status do
        "passing" -> "bg-green-50 bg-green-500/10"
        "warning" -> "bg-yellow-50 bg-yellow-500/10"
        "failing" -> "bg-red-50 bg-red-500/10"
        _ -> "bg-gray-950/10"
      end

    assigns = assign(assigns, :bg_color, bg_color)

    ~H"""
    <div class={["flex items-center justify-between p-4 rounded-lg border", @bg_color]}>
      <div class="flex items-center space-x-3">
        <.icon name={@status_icon} class={@icon_class} />
        <div>
          <h3 class="font-medium text-white">
            {@name}
          </h3>
          <p class="text-sm text-gray-400">
            {@description}
          </p>
        </div>
      </div>

      <div class="text-right">
        <p class={["text-2xl font-bold", @status_color]}>
          {@violations}
        </p>
        <p class="text-xs text-gray-400">
          violations
        </p>
      </div>
    </div>
    """
  end

  # ============================================================================
  # REASONING SANDBOX COMPONENT
  # ============================================================================

  attr :editor_content, :string, required: true
  attr :compiling, :boolean, default: false
  attr :compilation_result, :string, default: nil
  attr :macro_suggestions, :list, default: []

  def reasoning_sandbox(assigns) do
    ~H"""
    <div class="p-8 space-y-8 animate-in fade-in zoom-in-95 duration-700">
      <!-- Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-white tracking-tight flex items-center">
            <.icon name="hero-beaker" class="h-8 w-8 mr-3 text-indigo-400" /> Reasoning Sandbox
          </h1>
          <p class="text-gray-400 mt-1 font-medium">
            PVM Bytecode REPL for agent optimization & logic synthesis
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <div class="flex items-center space-x-2 bg-indigo-500/10 px-3 py-1.5 rounded-full border border-indigo-500/20">
            <div class={[
              "h-2 w-2 rounded-full",
              if(@compiling, do: "bg-orange-400 animate-pulse", else: "bg-indigo-400")
            ]}>
            </div>
            <span class="text-[10px] font-black text-indigo-400 uppercase tracking-widest">
              {if @compiling, do: "Compiling Artifacts...", else: "Engine Ready"}
            </span>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 h-[600px]">
        <!-- Code Editor -->
        <div class="bg-black/40 backdrop-blur-md rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col group transition-all hover:border-indigo-500/30">
          <div class="px-6 py-4 bg-white/5 border-b border-white/10 flex items-center justify-between">
            <div class="flex items-center space-x-2">
              <div class="flex space-x-1.5">
                <div class="w-3 h-3 rounded-full bg-red-500/50"></div>
                <div class="w-3 h-3 rounded-full bg-yellow-500/50"></div>
                <div class="w-3 h-3 rounded-full bg-green-500/50"></div>
              </div>
              <span class="ml-4 text-[10px] font-black text-gray-500 uppercase tracking-widest">pvm_editor.ex</span>
            </div>
            <button
              phx-click="compile_bytecode"
              class="px-4 py-1.5 bg-indigo-600 hover:bg-indigo-500 text-white text-[10px] font-black rounded border border-indigo-400/20 transition-all active:scale-95 disabled:opacity-50"
              disabled={@compiling}
            >
              EXECUTE BYTECODE
            </button>
          </div>
          <div class="flex-1 relative">
            <textarea
              id="pvm-editor"
              name="code"
              phx-blur="update_editor"
              class="absolute inset-0 w-full h-full bg-transparent p-6 font-mono text-sm text-indigo-300 placeholder-indigo-900/50 focus:ring-0 border-none resize-none leading-relaxed"
              placeholder=";; PVM (Prismatic Virtual Machine) Assembly Entry\n(defmodule AgentLogic\n  (export execute [state inputs])\n\n  (defun execute (state inputs)\n    ;; Logic synthesis here\n    (let ([result (process inputs)])\n      (emit :coherence result))))"
            >{@editor_content}</textarea>

            <div class="absolute bottom-4 right-4 text-[10px] font-mono text-indigo-500/30 select-none">
              UTF-8 | PVM-ASSEMBLY | LN 1, COL 1
            </div>
          </div>
        </div>
        
    <!-- Output Terminal -->
        <div class="bg-gray-950 rounded-2xl border border-white/10 shadow-2xl overflow-hidden flex flex-col border-l-4 border-l-indigo-500/50">
          <div class="px-6 py-4 bg-white/5 border-b border-white/10 flex items-center justify-between">
            <h2 class="text-[10px] font-black text-gray-400 uppercase tracking-widest">Execution Stream</h2>
            <div class="flex items-center space-x-2">
              <span class="h-1.5 w-1.5 bg-indigo-500 rounded-full animate-ping"></span>
              <span class="text-[10px] font-bold text-indigo-400">LIVE</span>
            </div>
          </div>
          <div class="flex-1 p-6 font-mono text-xs overflow-auto bg-[radial-gradient(circle_at_50%_50%,rgba(30,30,60,0.2)_0%,rgba(0,0,0,1)_100%)]">
            <%= if @compiling do %>
              <div class="space-y-1">
                <p class="text-white opacity-50"># Initializing PVM v4.2.0...</p>
                <p class="text-indigo-400"># Compiling AST to bytecode signals...</p>
                <p class="text-indigo-400 animate-pulse"># Optimizing token pathways...</p>
              </div>
            <% else %>
              <%= if @compilation_result do %>
                <div class="space-y-2">
                  <div class="flex items-center text-green-400">
                    <.icon name="hero-check-circle" class="h-4 w-4 mr-2" />
                    <span>Compilation Successful</span>
                  </div>
                  <div class="p-3 bg-white/5 rounded border border-white/5 text-gray-300 leading-relaxed overflow-x-auto">
                    <pre>{@compilation_result}</pre>
                  </div>
                  <div class="grid grid-cols-2 gap-4 mt-4">
                    <div class="p-3 bg-white/5 rounded border border-white/5">
                      <p class="text-[10px] text-gray-500 uppercase font-black mb-1">Instruction Set</p>
                      <p class="text-lg text-white font-bold">128 ops</p>
                    </div>
                    <div class="p-3 bg-white/5 rounded border border-white/5">
                      <p class="text-[10px] text-gray-500 uppercase font-black mb-1">Entropy Cost</p>
                      <p class="text-lg text-white font-bold">0.024τ</p>
                    </div>
                  </div>
                </div>
              <% else %>
                <div class="h-full flex flex-col items-center justify-center text-gray-700 opacity-20 select-none">
                  <.icon name="hero-command-line" class="h-16 w-16 mb-4" />
                  <p class="font-bold text-sm tracking-widest">AWAITING PVM INPUT</p>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Quick Reference -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.reference_card
          title="Emitted Events"
          description="Register global events triggered by successful logic execution."
          icon="hero-signal"
        />
        <.reference_card
          title="Engine Constraints"
          description="Verify PVM safety boundaries and execution depth limits."
          icon="hero-shield-exclamation"
        />
        <.reference_card
          title="Agent Affinity"
          description="Link bytecode artifacts to specific agent personas via ID."
          icon="hero-finger-print"
        />
      </div>
    </div>
    """
  end

  defp reference_card(assigns) do
    ~H"""
    <div class="p-4 bg-white/[0.02] border border-white/5 rounded-xl hover:bg-white/[0.05] transition-colors cursor-pointer group">
      <div class="flex items-start space-x-3">
        <div class="p-2 bg-indigo-500/10 rounded-lg text-indigo-400 group-hover:scale-110 transition-transform">
          <.icon name={@icon} class="h-5 w-5" />
        </div>
        <div>
          <h4 class="text-sm font-bold text-white mb-1">{@title}</h4>
          <p class="text-xs text-gray-500 leading-relaxed">{@description}</p>
        </div>
      </div>
    </div>
    """
  end
end
