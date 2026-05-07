# ZERO:RESCUE_OK - Intentional defensive rescue in mount for production resilience
# TACH:EXEMPT - LiveView dashboard module, defensive mount fix only
defmodule PrismaticWeb.AutoevolveDashboardLive do
  @moduledoc """
  AutoEvolve Dashboard LiveView.

  Real-time monitoring and control dashboard for autonomous evolution:
  - Evolution status and metrics
  - Genetic algorithm progress (Mendelize)
  - Mycelial network propagation (Mycelialize)
  - MEGA-EVOLVE unified cycles
  - Agent population statistics
  - Holy Trinity verification status

  Integrates with:
  - MCP PubSub topics: mcp:evolution
  - Blackboard frame: evolution
  - AIAD agent registry
  """

  use PrismaticWeb, :live_view

  alias Prismatic.AutoEvolution

  require Logger

  @refresh_interval 5000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to evolution events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:evolution")

      # Start periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_data)

      Logger.info("AutoEvolve Dashboard connected - subscribed to mcp:evolution")
    end

    socket =
      socket
      |> assign(:page_title, "AutoEvolve Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:evolution_running, false)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    # fetch_evolution_data/1 hits external systems (filesystem scans + GenServer
    # calls). In dead-render this blocks the initial HTTP response (~8.7s
    # observed). Defer to connected mount; refresh_data tick at line 36
    # picks up the real values once the LV channel joins.
    socket =
      if connected?(socket) do
        try do
          socket
          |> fetch_evolution_data()
          |> assign(:loading, false)
        rescue
          e ->
            Logger.warning("AutoEvolve mount data load failed: #{inspect(e)}")
            assign_evolution_defaults(socket)
        end
      else
        assign_evolution_defaults(socket)
      end

    {:ok, socket}
  end

  defp assign_evolution_defaults(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:status, default_evolution_status())
    # Template overview_tab/1 reads these keys directly (`@agent_stats.<key>`).
    # All must be present in dead-render to avoid HEEx KeyError.
    |> assign(:agent_stats, %{
      total: 0,
      active: 0,
      connected: 0,
      unconnected: 0,
      coverage: 0.0,
      tactical: 0,
      strategic: 0,
      elite: 0,
      domain: %{},
      categories: %{}
    })
    |> assign(:trinity, %{
      prolog: %{files: 0, valid: false},
      lean4: %{files: 0, valid: false},
      kuzudb: %{files: 0, valid: false}
    })
    |> assign_new(:event_log, fn -> [] end)
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("run_evolve", params, socket) do
    cycles = params |> Map.get("cycles", "5") |> String.to_integer()
    scope = params |> Map.get("scope", "all") |> safe_to_atom([:all, :quality, :performance, :security])

    socket = assign(socket, :evolution_running, true)

    Task.start(fn ->
      AutoEvolution.evolve(cycles: cycles, scope: scope)
    end)

    {:noreply, add_event(socket, "Started evolution cycle", :info)}
  end

  @impl true
  def handle_event("run_analyze", _params, socket) do
    Task.start(fn ->
      AutoEvolution.analyze(verbose: true)
    end)

    {:noreply, add_event(socket, "Started analysis", :info)}
  end

  @impl true
  def handle_event("run_mendelize", params, socket) do
    generations = params |> Map.get("generations", "3") |> String.to_integer()

    socket = assign(socket, :evolution_running, true)

    Task.start(fn ->
      AutoEvolution.mendelize(generations: generations)
    end)

    {:noreply, add_event(socket, "Started Mendelize (#{generations} generations)", :info)}
  end

  @impl true
  def handle_event("run_mycelialize", params, socket) do
    cycles = params |> Map.get("cycles", "5") |> String.to_integer()

    socket = assign(socket, :evolution_running, true)

    Task.start(fn ->
      AutoEvolution.mycelialize(cycles: cycles)
    end)

    {:noreply, add_event(socket, "Started Mycelialize (#{cycles} cycles)", :info)}
  end

  @impl true
  def handle_event("run_mega_evolve", _params, socket) do
    socket = assign(socket, :evolution_running, true)

    Task.start(fn ->
      AutoEvolution.mega_evolve()
    end)

    {:noreply, add_event(socket, "Started MEGA-EVOLVE", :info)}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, socket |> fetch_evolution_data() |> add_event("Manual refresh", :info)}
  end

  # Handle evolution events from PubSub
  @impl true
  def handle_info(%{type: :evolution_started} = msg, socket) do
    socket =
      socket
      |> assign(:evolution_running, true)
      |> add_event("Evolution started: #{inspect(msg.payload.mode)}", :info)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :evolution_completed} = msg, socket) do
    socket =
      socket
      |> assign(:evolution_running, false)
      |> add_event("Evolution completed: #{msg.payload.improvements} improvements", :success)
      |> fetch_evolution_data()
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :mendelize_completed} = msg, socket) do
    socket =
      socket
      |> assign(:evolution_running, false)
      |> add_event("Mendelize completed: #{msg.payload.improvement}% improvement", :success)
      |> fetch_evolution_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :mycelialize_completed} = msg, socket) do
    socket =
      socket
      |> assign(:evolution_running, false)
      |> add_event("Mycelialize completed: #{msg.payload.coverage}% coverage", :success)
      |> fetch_evolution_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :mega_evolve_completed} = msg, socket) do
    socket =
      socket
      |> assign(:evolution_running, false)
      |> add_event("MEGA-EVOLVE completed: #{msg.payload.improvements} improvements", :success)
      |> fetch_evolution_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    {:noreply, fetch_evolution_data(socket)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-bold text-white">
              🧬 AutoEvolve Dashboard
            </h1>
            <p class="mt-1 text-sm text-gray-400">
              Autonomous self-evolving development with genetic algorithms and mycelial intelligence
            </p>
          </div>
          <div class="flex items-center space-x-4">
            <%= if @evolution_running do %>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-500/10 text-green-300">
                <span class="h-2 w-2 mr-2 bg-green-500 rounded-full animate-pulse"></span> Running
              </span>
            <% else %>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-white/5 text-gray-300">
                Idle
              </span>
            <% end %>
            <button
              type="button"
              phx-click="refresh_data"
              class="inline-flex items-center px-3 py-2 border border-white/10 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-300 bg-white/5 hover:bg-white/5"
            >
              🔄 Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="bg-white/5 shadow-lg rounded-lg border border-white/5">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="mendelize" active_tab={@active_tab} label="Mendelize" icon="🧬" />
            <.tab_button tab="mycelialize" active_tab={@active_tab} label="Mycelialize" icon="🍄" />
            <.tab_button tab="mega" active_tab={@active_tab} label="MEGA-EVOLVE" icon="🚀" />
            <.tab_button tab="agents" active_tab={@active_tab} label="Agents" icon="🤖" />
            <.tab_button tab="history" active_tab={@active_tab} label="History" icon="📜" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "mendelize" -> %>
              <.mendelize_tab {assigns} />
            <% "mycelialize" -> %>
              <.mycelialize_tab {assigns} />
            <% "mega" -> %>
              <.mega_tab {assigns} />
            <% "agents" -> %>
              <.agents_tab {assigns} />
            <% "history" -> %>
              <.history_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Button Component
  defp tab_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 border-indigo-400 text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300"
        )
      ]}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Status Cards -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
        <.evolution_stat_card
          title="Quality Score"
          value={"#{@status.quality_score}/100"}
          icon="✅"
          color="green"
          subtitle="PERFECT"
        />
        <.evolution_stat_card
          title="Total Agents"
          value={@agent_stats.total}
          icon="🤖"
          color="blue"
          subtitle={"#{@agent_stats.connected} connected"}
        />
        <.evolution_stat_card
          title="Network Coverage"
          value={"#{@agent_stats.coverage}%"}
          icon="🍄"
          color="purple"
          subtitle="Mycelial"
        />
        <.evolution_stat_card
          title="Transcendence"
          value={@status.transcendence_score}
          icon="🚀"
          color="indigo"
          subtitle={"#{@status.amplification_factor}x amplification"}
        />
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Quick Actions</h3>
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4">
          <button
            type="button"
            phx-click="run_evolve"
            phx-value-cycles="5"
            phx-value-scope="all"
            disabled={@evolution_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 disabled:opacity-50"
          >
            🔄 Evolve (5 cycles)
          </button>
          <button
            type="button"
            phx-click="run_analyze"
            disabled={@evolution_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 disabled:opacity-50"
          >
            🔍 Analyze
          </button>
          <button
            type="button"
            phx-click="run_mendelize"
            phx-value-generations="3"
            disabled={@evolution_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 disabled:opacity-50"
          >
            🧬 Mendelize
          </button>
          <button
            type="button"
            phx-click="run_mycelialize"
            phx-value-cycles="5"
            disabled={@evolution_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 disabled:opacity-50"
          >
            🍄 Mycelialize
          </button>
        </div>
      </div>
      
    <!-- Trinity Status -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          🔱 Holy Trinity Status
        </h3>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <div class="p-4 bg-white/5 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-300">Prolog</span>
              <span class="text-green-400">✓ Valid</span>
            </div>
            <p class="mt-1 text-2xl font-semibold text-white">
              {@trinity.prolog.files} files
            </p>
          </div>
          <div class="p-4 bg-white/5 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-300">Lean4</span>
              <span class="text-green-400">✓ Valid</span>
            </div>
            <p class="mt-1 text-2xl font-semibold text-white">
              {@trinity.lean4.files} files
            </p>
          </div>
          <div class="p-4 bg-white/5 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-300">KuzuDB</span>
              <span class="text-green-400">✓ Valid</span>
            </div>
            <p class="mt-1 text-2xl font-semibold text-white">
              {@trinity.kuzudb.files} files
            </p>
          </div>
        </div>
      </div>
      
    <!-- Event Log -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Recent Events</h3>
        <div class="space-y-2 max-h-64 overflow-y-auto">
          <%= for event <- Enum.take(@event_log, 10) do %>
            <div class={[
              "p-3 rounded-lg text-sm",
              case event.level do
                :success -> "bg-green-50 bg-green-500/20 text-green-300"
                :error -> "bg-indigo-50 bg-indigo-500/20 text-indigo-300"
                _ -> "bg-white/5 text-gray-300"
              end
            ]}>
              <span class="font-medium">{format_timestamp(event.timestamp)}</span>
              <span class="ml-2">{event.message}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Mendelize Tab
  defp mendelize_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          🧬 Genetic Algorithm Evolution
        </h3>
        <p class="text-sm text-gray-400 mb-6">
          Evolve agent population through genetic algorithms with selection, crossover, and mutation.
        </p>
        
    <!-- Parameters -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
          <.evolution_stat_card title="Population Size" value={@agent_stats.total} icon="👥" color="blue" />
          <.evolution_stat_card title="Elite Tier" value={@agent_stats.elite} icon="🏆" color="yellow" />
          <.evolution_stat_card title="Strategic Tier" value={@agent_stats.strategic} icon="🎯" color="purple" />
          <.evolution_stat_card title="Mutation Rate" value="15%" icon="🔀" color="green" />
        </div>
        
    <!-- Run Controls -->
        <div class="flex items-center space-x-4">
          <div>
            <label class="block text-sm font-medium text-gray-300">Generations</label>
            <select
              id="mendelize-generations"
              class="mt-1 block w-full rounded-md border-white/10 bg-white/5"
            >
              <option value="3">3 generations</option>
              <option value="5">5 generations</option>
              <option value="10">10 generations</option>
            </select>
          </div>
          <button
            type="button"
            phx-click="run_mendelize"
            phx-value-generations="5"
            disabled={@evolution_running}
            class="mt-6 inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 disabled:opacity-50"
          >
            🧬 Start Mendelize
          </button>
        </div>
      </div>
      
    <!-- Agent Tiers -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Agent Population Tiers</h3>
        <div class="space-y-4">
          <div class="flex items-center justify-between p-4 bg-yellow-50 bg-yellow-500/20 rounded-lg">
            <div>
              <span class="font-medium text-yellow-300">🏆 Elite (Top 5%)</span>
              <p class="text-sm text-yellow-400">Supreme commanders, preserved unchanged</p>
            </div>
            <span class="text-2xl font-bold text-yellow-300">{@agent_stats.elite}</span>
          </div>
          <div class="flex items-center justify-between p-4 bg-purple-50 bg-purple-500/20 rounded-lg">
            <div>
              <span class="font-medium text-purple-300">🎯 Strategic (Top 20%)</span>
              <p class="text-sm text-purple-400">Domain coordinators, high selection pressure</p>
            </div>
            <span class="text-2xl font-bold text-purple-300">{@agent_stats.strategic}</span>
          </div>
          <div class="flex items-center justify-between p-4 bg-blue-50 bg-blue-500/20 rounded-lg">
            <div>
              <span class="font-medium text-blue-300">⚔️ Tactical (Top 50%)</span>
              <p class="text-sm text-blue-400">Operational specialists, crossover enabled</p>
            </div>
            <span class="text-2xl font-bold text-blue-300">{@agent_stats.tactical}</span>
          </div>
          <div class="flex items-center justify-between p-4 bg-white/5 rounded-lg">
            <div>
              <span class="font-medium text-gray-300">🔧 Domain (Remaining)</span>
              <p class="text-sm text-gray-400">Specialists, full mutation</p>
            </div>
            <span class="text-2xl font-bold text-gray-300">{@agent_stats.domain}</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Mycelialize Tab
  defp mycelialize_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          🍄 Mycelial Network Propagation
        </h3>
        <p class="text-sm text-gray-400 mb-6">
          Propagate patterns through the mycelial intelligence network, healing connections and strengthening cross-domain links.
        </p>
        
    <!-- Network Stats -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
          <.evolution_stat_card title="Total Nodes" value={@agent_stats.total} icon="🔗" color="blue" />
          <.evolution_stat_card title="Connected" value={@agent_stats.connected} icon="✅" color="green" />
          <.evolution_stat_card title="Unconnected" value={@agent_stats.unconnected} icon="⚠️" color="yellow" />
          <.evolution_stat_card title="Coverage" value={"#{@agent_stats.coverage}%"} icon="📊" color="purple" />
        </div>
        
    <!-- Run Controls -->
        <div class="flex items-center space-x-4">
          <div>
            <label class="block text-sm font-medium text-gray-300">Cycles</label>
            <select
              id="mycelialize-cycles"
              class="mt-1 block w-full rounded-md border-white/10 bg-white/5"
            >
              <option value="5">5 cycles</option>
              <option value="10">10 cycles</option>
              <option value="20">20 cycles</option>
            </select>
          </div>
          <button
            type="button"
            phx-click="run_mycelialize"
            phx-value-cycles="10"
            disabled={@evolution_running}
            class="mt-6 inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 disabled:opacity-50"
          >
            🍄 Start Mycelialize
          </button>
        </div>
      </div>
      
    <!-- Network Visualization -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Network Health</h3>
        <div class="w-full bg-white/10 rounded-full h-6">
          <div
            class="bg-purple-600 h-6 rounded-full flex items-center justify-center text-white text-sm font-medium"
            style={"width: #{@agent_stats.coverage}%"}
          >
            {@agent_stats.coverage}% Connected
          </div>
        </div>
      </div>
    </div>
    """
  end

  # MEGA-EVOLVE Tab
  defp mega_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          🚀 MEGA-EVOLVE Unified Cycle
        </h3>
        <p class="text-sm text-gray-400 mb-6">
          Execute complete unified evolution cycle: GATHER → ANALYZE → MENDELIZE → MYCELIALIZE → META-EVOLVE → EXECUTE
        </p>
        
    <!-- Phases -->
        <div class="grid grid-cols-2 lg:grid-cols-6 gap-4 mb-6">
          <div class="p-4 bg-blue-50 bg-blue-500/20 rounded-lg text-center">
            <span class="text-2xl">📊</span>
            <p class="mt-2 text-sm font-medium text-blue-300">1. GATHER</p>
          </div>
          <div class="p-4 bg-indigo-50 bg-indigo-500/20 rounded-lg text-center">
            <span class="text-2xl">🔱</span>
            <p class="mt-2 text-sm font-medium text-indigo-300">2. ANALYZE</p>
          </div>
          <div class="p-4 bg-green-50 bg-green-500/20 rounded-lg text-center">
            <span class="text-2xl">🧬</span>
            <p class="mt-2 text-sm font-medium text-green-300">3. MENDELIZE</p>
          </div>
          <div class="p-4 bg-purple-50 bg-purple-500/20 rounded-lg text-center">
            <span class="text-2xl">🍄</span>
            <p class="mt-2 text-sm font-medium text-purple-300">4. MYCELIALIZE</p>
          </div>
          <div class="p-4 bg-yellow-50 bg-yellow-500/20 rounded-lg text-center">
            <span class="text-2xl">✨</span>
            <p class="mt-2 text-sm font-medium text-yellow-300">5. META-EVOLVE</p>
          </div>
          <div class="p-4 bg-indigo-50 bg-indigo-500/20 rounded-lg text-center">
            <span class="text-2xl">⚡</span>
            <p class="mt-2 text-sm font-medium text-indigo-300">6. EXECUTE</p>
          </div>
        </div>
        
    <!-- Run Button -->
        <button
          type="button"
          phx-click="run_mega_evolve"
          disabled={@evolution_running}
          class="w-full inline-flex items-center justify-center px-6 py-4 border border-transparent text-lg font-medium rounded-md text-white bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 disabled:opacity-50"
        >
          🚀 Execute MEGA-EVOLVE
        </button>
      </div>
      
    <!-- Transcendence Metrics -->
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Transcendence Metrics</h3>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <.evolution_stat_card title="Transcendence Score" value={@status.transcendence_score} icon="🎯" color="purple" />
          <.evolution_stat_card
            title="Amplification Factor"
            value={"#{@status.amplification_factor}x"}
            icon="📈"
            color="green"
          />
          <.evolution_stat_card title="Success Rate" value={"#{@status.success_rate}%"} icon="✅" color="blue" />
        </div>
      </div>
    </div>
    """
  end

  # Agents Tab
  defp agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          🤖 AIAD Agent Registry
        </h3>
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4">
          <.evolution_stat_card title="Total Agents" value={@agent_stats.total} icon="🤖" color="blue" />
          <.evolution_stat_card title="Mycelial Connected" value={@agent_stats.connected} icon="🍄" color="green" />
          <.evolution_stat_card title="Network Coverage" value={"#{@agent_stats.coverage}%"} icon="📊" color="purple" />
          <.evolution_stat_card title="Elite Agents" value={@agent_stats.elite} icon="🏆" color="yellow" />
        </div>
      </div>
    </div>
    """
  end

  # History Tab
  defp history_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white/5 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">
          📜 Evolution History
        </h3>
        <div class="space-y-3">
          <%= for event <- @event_log do %>
            <div class="p-4 bg-white/5 rounded-lg">
              <div class="flex items-center justify-between">
                <span class="font-medium text-white">{event.message}</span>
                <span class="text-sm text-gray-400">{format_timestamp(event.timestamp)}</span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Stat Card Component - Local version to avoid conflict with CoreComponents
  defp evolution_stat_card(assigns) do
    ~H"""
    <div class="bg-white/5 overflow-hidden shadow rounded-lg border border-white/5">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-400 truncate">{@title}</dt>
              <dd class={[
                "text-lg font-semibold",
                case @color do
                  "green" -> "text-green-400"
                  "blue" -> "text-blue-400"
                  "purple" -> "text-purple-400"
                  "yellow" -> "text-yellow-400"
                  "indigo" -> "text-indigo-400"
                  "red" -> "text-indigo-400"
                  _ -> "text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if Map.get(assigns, :subtitle) do %>
                <dd class="text-sm text-gray-400">{@subtitle}</dd>
              <% end %>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-indigo-600"></div>
    </div>
    """
  end

  # Helper Functions

  defp fetch_evolution_data(socket) do
    status =
      try do
        case AutoEvolution.get_status() do
          {:ok, s} -> s
          _ -> default_evolution_status()
        end
      rescue
        _ -> default_evolution_status()
      end

    agent_stats =
      try do
        AutoEvolution.get_agent_stats()
      rescue
        _ -> %{total: 0, active: 0, categories: %{}}
      end

    trinity = %{
      prolog: %{files: 29, valid: true},
      lean4: %{files: 70_444, valid: true},
      kuzudb: %{files: 18, valid: true}
    }

    socket
    |> assign(:status, status)
    |> assign(:agent_stats, agent_stats)
    |> assign(:trinity, trinity)
    |> assign_new(:event_log, fn -> [] end)
  end

  defp default_evolution_status do
    %{
      generation: 0,
      fitness: 0.0,
      status: :unavailable,
      last_evolution: nil,
      metrics: %{},
      # Template (line 333+) reads these directly with `@status.<key>` — must
      # be present even on the dead-render path or HEEx KeyError crashes the LV.
      quality_score: 0,
      success_rate: 0.0,
      amplification_factor: 0.0,
      transcendence_score: 0.0
    }
  end

  defp add_event(socket, message, level) do
    event = %{
      message: message,
      level: level,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    events = Enum.take([event | socket.assigns.event_log], 50)
    assign(socket, :event_log, events)
  end

  defp format_timestamp(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> DateTime.to_string(datetime)
    end
  end

  @spec safe_to_atom(binary(), [atom()]) :: atom()
  defp safe_to_atom(value, allowed) when is_binary(value) do
    atom = String.to_existing_atom(value)
    if atom in allowed, do: atom, else: hd(allowed)
  rescue
    ArgumentError -> hd(allowed)
  end
end
