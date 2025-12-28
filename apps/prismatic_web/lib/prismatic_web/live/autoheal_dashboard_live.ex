defmodule PrismaticWeb.AutohealDashboardLive do
  @moduledoc """
  AutoHeal Dashboard LiveView.

  Real-time monitoring and control dashboard for autonomous self-healing:
  - System health status and metrics
  - Issue detection and scanning
  - Automatic repair operations
  - Healing level management (L1-L5)
  - SEADF coordinator integration

  Integrates with:
  - MCP PubSub topics: mcp:healing
  - Blackboard frame: healing
  - AIAD agent registry
  - SEADF EnhancedHealingCoordinator
  """

  use PrismaticWeb, :live_view

  alias Prismatic.AutoHealing

  require Logger

  @refresh_interval 5000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to healing events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:healing")

      # Start periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_data)

      Logger.info("AutoHeal Dashboard connected - subscribed to mcp:healing")
    end

    socket =
      socket
      |> assign(:page_title, "AutoHeal Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:healing_running, false)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> fetch_healing_data()
      |> assign(:loading, false)

    {:ok, socket}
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
  def handle_event("run_scan", params, socket) do
    scope = params |> Map.get("scope", "all") |> String.to_existing_atom()

    Task.start(fn ->
      AutoHealing.scan(scope: scope, verbose: true)
    end)

    {:noreply, add_event(socket, "Started system scan (#{scope})", :info)}
  end

  @impl true
  def handle_event("run_fix", params, socket) do
    level = params |> Map.get("level", "autonomous") |> String.to_existing_atom()
    scope = params |> Map.get("scope", "all") |> String.to_existing_atom()

    socket = assign(socket, :healing_running, true)

    Task.start(fn ->
      AutoHealing.fix(level: level, scope: scope, verbose: true)
    end)

    {:noreply, add_event(socket, "Started healing with level: #{level}", :info)}
  end

  @impl true
  def handle_event("run_continuous", params, socket) do
    cycles = params |> Map.get("cycles", "5") |> String.to_integer()
    level = params |> Map.get("level", "autonomous") |> String.to_existing_atom()

    socket = assign(socket, :healing_running, true)

    Task.start(fn ->
      AutoHealing.continuous(cycles: cycles, level: level, verbose: true)
    end)

    {:noreply, add_event(socket, "Started continuous healing (#{cycles} cycles)", :info)}
  end

  @impl true
  def handle_event("generate_report", _params, socket) do
    Task.start(fn ->
      AutoHealing.report(verbose: true)
    end)

    {:noreply, add_event(socket, "Generating healing report...", :info)}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, socket |> fetch_healing_data() |> add_event("Manual refresh", :info)}
  end

  # Handle healing events from PubSub
  @impl true
  def handle_info(%{type: :scan_completed} = msg, socket) do
    socket =
      socket
      |> add_event(
        "Scan completed: #{msg.payload.total} issues found",
        if(msg.payload.total == 0, do: :success, else: :warning)
      )
      |> fetch_healing_data()
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :fix_started} = msg, socket) do
    socket =
      socket
      |> assign(:healing_running, true)
      |> add_event("Healing started: #{msg.payload.level} level", :info)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :fix_completed} = msg, socket) do
    socket =
      socket
      |> assign(:healing_running, false)
      |> add_event(
        "Healing completed: #{msg.payload.fixed_count} fixed, #{msg.payload.remaining} remaining",
        if(msg.payload.remaining == 0, do: :success, else: :warning)
      )
      |> fetch_healing_data()
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :continuous_started} = msg, socket) do
    socket =
      socket
      |> assign(:healing_running, true)
      |> add_event("Continuous healing started: #{msg.payload.cycles} cycles", :info)

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :continuous_completed} = msg, socket) do
    socket =
      socket
      |> assign(:healing_running, false)
      |> add_event("Continuous healing completed: #{msg.payload.total_fixed} fixed", :success)
      |> fetch_healing_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{type: :report_generated} = msg, socket) do
    socket = add_event(socket, "Report generated: #{msg.payload.path}", :success)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    {:noreply, fetch_healing_data(socket)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
              🏥 AutoHeal Dashboard
            </h1>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Autonomous self-healing with 5-level healing capabilities and SEADF integration
            </p>
          </div>
          <div class="flex items-center space-x-4">
            <%= if @healing_running do %>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300">
                <span class="h-2 w-2 mr-2 bg-green-500 rounded-full animate-pulse"></span> Healing
              </span>
            <% else %>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                Idle
              </span>
            <% end %>
            <button
              type="button"
              phx-click="refresh_data"
              class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              🔄 Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="scan" active_tab={@active_tab} label="Scan" icon="🔍" />
            <.tab_button tab="fix" active_tab={@active_tab} label="Fix" icon="🔧" />
            <.tab_button tab="levels" active_tab={@active_tab} label="Levels" icon="📊" />
            <.tab_button tab="seadf" active_tab={@active_tab} label="SEADF" icon="⚙️" />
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
            <% "scan" -> %>
              <.scan_tab {assigns} />
            <% "fix" -> %>
              <.fix_tab {assigns} />
            <% "levels" -> %>
              <.levels_tab {assigns} />
            <% "seadf" -> %>
              <.seadf_tab {assigns} />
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
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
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
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.healing_stat_card
          title="System Status"
          value={health_status_text(@health.status)}
          icon={health_status_icon(@health.status)}
          color={health_status_color(@health.status)}
          subtitle={@health.status}
        />
        <.healing_stat_card
          title="Quality Score"
          value={"#{@health.quality_score}/100"}
          icon="✅"
          color="green"
          subtitle="PERFECT"
        />
        <.healing_stat_card
          title="Network Coverage"
          value={"#{@health.network_coverage}%"}
          icon="🍄"
          color="purple"
          subtitle="Mycelial"
        />
        <.healing_stat_card
          title="Success Rate"
          value={"#{@health.success_rate}%"}
          icon="📈"
          color="blue"
          subtitle="Healing"
        />
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Quick Actions</h3>
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="all"
            disabled={@healing_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 disabled:opacity-50"
          >
            🔍 Full Scan
          </button>
          <button
            type="button"
            phx-click="run_fix"
            phx-value-level="reactive"
            phx-value-scope="all"
            disabled={@healing_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 disabled:opacity-50"
          >
            🔧 Quick Fix (L1)
          </button>
          <button
            type="button"
            phx-click="run_fix"
            phx-value-level="autonomous"
            phx-value-scope="all"
            disabled={@healing_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 disabled:opacity-50"
          >
            ⚡ Full Heal (L5)
          </button>
          <button
            type="button"
            phx-click="generate_report"
            disabled={@healing_running}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 disabled:opacity-50"
          >
            📊 Report
          </button>
        </div>
      </div>
      
    <!-- Component Status -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          🛡️ Component Status
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Compilation</span>
              <span class="text-green-600 dark:text-green-400">✓ {@health.compilation}</span>
            </div>
          </div>
          <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Tests</span>
              <span class="text-green-600 dark:text-green-400">✓ {@health.tests}</span>
            </div>
          </div>
          <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Quality Gates</span>
              <span class="text-green-600 dark:text-green-400">✓ {@health.quality_gates}</span>
            </div>
          </div>
          <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Network</span>
              <span class="text-green-600 dark:text-green-400">✓ {@health.network_coverage}%</span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Event Log -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Recent Events</h3>
        <div class="space-y-2 max-h-64 overflow-y-auto">
          <%= for event <- Enum.take(@event_log, 10) do %>
            <div class={[
              "p-3 rounded-lg text-sm",
              case event.level do
                :success -> "bg-green-50 dark:bg-green-900/20 text-green-800 dark:text-green-300"
                :error -> "bg-red-50 dark:bg-red-900/20 text-red-800 dark:text-red-300"
                :warning -> "bg-yellow-50 dark:bg-yellow-900/20 text-yellow-800 dark:text-yellow-300"
                _ -> "bg-gray-50 dark:bg-gray-700 text-gray-800 dark:text-gray-300"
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

  # Scan Tab
  defp scan_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          🔍 Issue Detection Scanner
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Scan the system for issues across different scopes: compilation, tests, quality gates, and network.
        </p>
        
    <!-- Scope Selection -->
        <div class="grid grid-cols-2 md:grid-cols-5 gap-4 mb-6">
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="all"
            disabled={@healing_running}
            class="p-4 bg-indigo-50 dark:bg-indigo-900/20 rounded-lg text-center hover:bg-indigo-100 dark:hover:bg-indigo-900/30 disabled:opacity-50"
          >
            <span class="text-2xl">🔄</span>
            <p class="mt-2 text-sm font-medium text-indigo-800 dark:text-indigo-300">All</p>
          </button>
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="compilation"
            disabled={@healing_running}
            class="p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg text-center hover:bg-blue-100 dark:hover:bg-blue-900/30 disabled:opacity-50"
          >
            <span class="text-2xl">🔨</span>
            <p class="mt-2 text-sm font-medium text-blue-800 dark:text-blue-300">Compilation</p>
          </button>
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="tests"
            disabled={@healing_running}
            class="p-4 bg-green-50 dark:bg-green-900/20 rounded-lg text-center hover:bg-green-100 dark:hover:bg-green-900/30 disabled:opacity-50"
          >
            <span class="text-2xl">🧪</span>
            <p class="mt-2 text-sm font-medium text-green-800 dark:text-green-300">Tests</p>
          </button>
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="quality"
            disabled={@healing_running}
            class="p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg text-center hover:bg-yellow-100 dark:hover:bg-yellow-900/30 disabled:opacity-50"
          >
            <span class="text-2xl">✅</span>
            <p class="mt-2 text-sm font-medium text-yellow-800 dark:text-yellow-300">Quality</p>
          </button>
          <button
            type="button"
            phx-click="run_scan"
            phx-value-scope="network"
            disabled={@healing_running}
            class="p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg text-center hover:bg-purple-100 dark:hover:bg-purple-900/30 disabled:opacity-50"
          >
            <span class="text-2xl">🍄</span>
            <p class="mt-2 text-sm font-medium text-purple-800 dark:text-purple-300">Network</p>
          </button>
        </div>
        
    <!-- Last Scan Results -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <h4 class="text-md font-medium text-gray-900 dark:text-white mb-4">Latest Scan Results</h4>
          <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
            <.healing_stat_card title="Compilation" value={@scan_results.compilation} icon="🔨" color="blue" />
            <.healing_stat_card title="Tests" value={@scan_results.tests} icon="🧪" color="green" />
            <.healing_stat_card title="Quality" value={@scan_results.quality} icon="✅" color="yellow" />
            <.healing_stat_card title="Network" value={@scan_results.network} icon="🍄" color="purple" />
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Fix Tab
  defp fix_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          🔧 Automatic Repair
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Apply automatic fixes based on selected healing level and scope.
        </p>
        
    <!-- Level Selection -->
        <div class="mb-6">
          <h4 class="text-md font-medium text-gray-900 dark:text-white mb-4">Select Healing Level</h4>
          <div class="grid grid-cols-1 md:grid-cols-5 gap-4">
            <button
              type="button"
              phx-click="run_fix"
              phx-value-level="reactive"
              phx-value-scope="all"
              disabled={@healing_running}
              class="p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg text-center hover:bg-blue-100 dark:hover:bg-blue-900/30 disabled:opacity-50 border-2 border-transparent hover:border-blue-500"
            >
              <span class="text-2xl">⚡</span>
              <p class="mt-2 text-sm font-bold text-blue-800 dark:text-blue-300">L1: Reactive</p>
              <p class="text-xs text-blue-600 dark:text-blue-400">Fix detected issues</p>
            </button>
            <button
              type="button"
              phx-click="run_fix"
              phx-value-level="predictive"
              phx-value-scope="all"
              disabled={@healing_running}
              class="p-4 bg-green-50 dark:bg-green-900/20 rounded-lg text-center hover:bg-green-100 dark:hover:bg-green-900/30 disabled:opacity-50 border-2 border-transparent hover:border-green-500"
            >
              <span class="text-2xl">🔮</span>
              <p class="mt-2 text-sm font-bold text-green-800 dark:text-green-300">L2: Predictive</p>
              <p class="text-xs text-green-600 dark:text-green-400">Heal before issues</p>
            </button>
            <button
              type="button"
              phx-click="run_fix"
              phx-value-level="preventive"
              phx-value-scope="all"
              disabled={@healing_running}
              class="p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg text-center hover:bg-yellow-100 dark:hover:bg-yellow-900/30 disabled:opacity-50 border-2 border-transparent hover:border-yellow-500"
            >
              <span class="text-2xl">🛡️</span>
              <p class="mt-2 text-sm font-bold text-yellow-800 dark:text-yellow-300">L3: Preventive</p>
              <p class="text-xs text-yellow-600 dark:text-yellow-400">System hardening</p>
            </button>
            <button
              type="button"
              phx-click="run_fix"
              phx-value-level="evolutionary"
              phx-value-scope="all"
              disabled={@healing_running}
              class="p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg text-center hover:bg-purple-100 dark:hover:bg-purple-900/30 disabled:opacity-50 border-2 border-transparent hover:border-purple-500"
            >
              <span class="text-2xl">🧬</span>
              <p class="mt-2 text-sm font-bold text-purple-800 dark:text-purple-300">L4: Evolutionary</p>
              <p class="text-xs text-purple-600 dark:text-purple-400">Continuous improvement</p>
            </button>
            <button
              type="button"
              phx-click="run_fix"
              phx-value-level="autonomous"
              phx-value-scope="all"
              disabled={@healing_running}
              class="p-4 bg-indigo-50 dark:bg-indigo-900/20 rounded-lg text-center hover:bg-indigo-100 dark:hover:bg-indigo-900/30 disabled:opacity-50 border-2 border-transparent hover:border-indigo-500"
            >
              <span class="text-2xl">🤖</span>
              <p class="mt-2 text-sm font-bold text-indigo-800 dark:text-indigo-300">L5: Autonomous</p>
              <p class="text-xs text-indigo-600 dark:text-indigo-400">Full self-management</p>
            </button>
          </div>
        </div>
        
    <!-- Continuous Mode -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <h4 class="text-md font-medium text-gray-900 dark:text-white mb-4">Continuous Healing</h4>
          <div class="flex items-center space-x-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">Cycles</label>
              <select
                id="heal-cycles"
                class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700"
              >
                <option value="3">3 cycles</option>
                <option value="5">5 cycles</option>
                <option value="10">10 cycles</option>
              </select>
            </div>
            <button
              type="button"
              phx-click="run_continuous"
              phx-value-cycles="5"
              phx-value-level="autonomous"
              disabled={@healing_running}
              class="mt-6 inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 disabled:opacity-50"
            >
              🔄 Start Continuous Healing
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Levels Tab
  defp levels_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          📊 Healing Levels Reference
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Understanding the 5-level autonomous healing capability progression.
        </p>

        <div class="space-y-4">
          <div class="flex items-center justify-between p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg">
            <div class="flex items-center">
              <span class="text-2xl mr-4">⚡</span>
              <div>
                <span class="font-medium text-blue-800 dark:text-blue-300">L1: Reactive</span>
                <p class="text-sm text-blue-600 dark:text-blue-400">Traditional healing in response to detected issues</p>
              </div>
            </div>
            <span class="text-blue-800 dark:text-blue-300 font-bold">Basic</span>
          </div>

          <div class="flex items-center justify-between p-4 bg-green-50 dark:bg-green-900/20 rounded-lg">
            <div class="flex items-center">
              <span class="text-2xl mr-4">🔮</span>
              <div>
                <span class="font-medium text-green-800 dark:text-green-300">L2: Predictive</span>
                <p class="text-sm text-green-600 dark:text-green-400">Healing before issues manifest</p>
              </div>
            </div>
            <span class="text-green-800 dark:text-green-300 font-bold">Advanced</span>
          </div>

          <div class="flex items-center justify-between p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
            <div class="flex items-center">
              <span class="text-2xl mr-4">🛡️</span>
              <div>
                <span class="font-medium text-yellow-800 dark:text-yellow-300">L3: Preventive</span>
                <p class="text-sm text-yellow-600 dark:text-yellow-400">System hardening to prevent issue categories</p>
              </div>
            </div>
            <span class="text-yellow-800 dark:text-yellow-300 font-bold">Proactive</span>
          </div>

          <div class="flex items-center justify-between p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg">
            <div class="flex items-center">
              <span class="text-2xl mr-4">🧬</span>
              <div>
                <span class="font-medium text-purple-800 dark:text-purple-300">L4: Evolutionary</span>
                <p class="text-sm text-purple-600 dark:text-purple-400">Continuous improvement of healing capabilities</p>
              </div>
            </div>
            <span class="text-purple-800 dark:text-purple-300 font-bold">Adaptive</span>
          </div>

          <div class="flex items-center justify-between p-4 bg-indigo-50 dark:bg-indigo-900/20 rounded-lg">
            <div class="flex items-center">
              <span class="text-2xl mr-4">🤖</span>
              <div>
                <span class="font-medium text-indigo-800 dark:text-indigo-300">L5: Autonomous</span>
                <p class="text-sm text-indigo-600 dark:text-indigo-400">Complete self-management without intervention</p>
              </div>
            </div>
            <span class="text-indigo-800 dark:text-indigo-300 font-bold">Ultimate</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # SEADF Tab
  defp seadf_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          ⚙️ SEADF Integration
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Self-Evolving Autonomous Development Framework integration status and controls.
        </p>
        
    <!-- SEADF Status -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
          <.healing_stat_card
            title="Coordinator"
            value={if(@seadf.coordinator_running, do: "Running", else: "Stopped")}
            icon={if(@seadf.coordinator_running, do: "✅", else: "❌")}
            color={if(@seadf.coordinator_running, do: "green", else: "red")}
          />
          <.healing_stat_card
            title="Healing Level"
            value={"L5: #{@seadf.level}"}
            icon="📊"
            color="purple"
          />
          <.healing_stat_card
            title="Auto Rollback"
            value={if(@seadf.auto_rollback, do: "Enabled", else: "Disabled")}
            icon="🔄"
            color="blue"
          />
          <.healing_stat_card
            title="Quality"
            value={@seadf.quality_preservation}
            icon="✅"
            color="green"
          />
        </div>
        
    <!-- SEADF Capabilities -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <h4 class="text-md font-medium text-gray-900 dark:text-white mb-4">Coordinator Capabilities</h4>
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <h5 class="font-medium text-gray-900 dark:text-white">Issue Detection</h5>
              <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                Continuous monitoring of compilation, tests, quality gates, and network
              </p>
            </div>
            <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <h5 class="font-medium text-gray-900 dark:text-white">Automatic Repair</h5>
              <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                5-level healing from reactive to fully autonomous
              </p>
            </div>
            <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <h5 class="font-medium text-gray-900 dark:text-white">Quality Preservation</h5>
              <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                Maintains 100/100 quality score with rollback protection
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # History Tab
  defp history_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">
            📜 Healing History
          </h3>
          <button
            type="button"
            phx-click="generate_report"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            📊 Generate Report
          </button>
        </div>
        <div class="space-y-3">
          <%= for event <- @event_log do %>
            <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class="flex items-center justify-between">
                <div class="flex items-center">
                  <span class={[
                    "h-2 w-2 rounded-full mr-3",
                    case event.level do
                      :success -> "bg-green-500"
                      :error -> "bg-red-500"
                      :warning -> "bg-yellow-500"
                      _ -> "bg-gray-500"
                    end
                  ]}>
                  </span>
                  <span class="font-medium text-gray-900 dark:text-white">{event.message}</span>
                </div>
                <span class="text-sm text-gray-500 dark:text-gray-400">{format_timestamp(event.timestamp)}</span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Stat Card Component
  defp healing_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">{@title}</dt>
              <dd class={[
                "text-lg font-semibold",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if Map.get(assigns, :subtitle) do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">{@subtitle}</dd>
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

  defp fetch_healing_data(socket) do
    {:ok, health} = AutoHealing.get_health()
    seadf = AutoHealing.seadf_status()

    scan_results = %{
      compilation: 0,
      tests: 0,
      quality: 0,
      network: 0
    }

    socket
    |> assign(:health, health)
    |> assign(:seadf, seadf)
    |> assign(:scan_results, scan_results)
    |> assign_new(:event_log, fn -> [] end)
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

  defp health_status_text(:healthy), do: "Healthy"
  defp health_status_text(:degraded), do: "Degraded"
  defp health_status_text(:unhealthy), do: "Unhealthy"
  defp health_status_text(_), do: "Unknown"

  defp health_status_icon(:healthy), do: "✅"
  defp health_status_icon(:degraded), do: "⚠️"
  defp health_status_icon(:unhealthy), do: "❌"
  defp health_status_icon(_), do: "❓"

  defp health_status_color(:healthy), do: "green"
  defp health_status_color(:degraded), do: "yellow"
  defp health_status_color(:unhealthy), do: "red"
  defp health_status_color(_), do: "gray"
end
