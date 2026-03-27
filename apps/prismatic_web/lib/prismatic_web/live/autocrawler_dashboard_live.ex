defmodule PrismaticWeb.AutoCrawlerDashboardLive do
  @moduledoc """
  AutoCrawler Dashboard - Real-time monitoring and control interface.

  Comprehensive real-time dashboard for AutoCrawler operations:
  - Live run status with progress visualization
  - Real-time metrics and performance monitoring
  - Interactive crawl control (start/pause/resume/abort)
  - Evidence chain visualization and audit trail
  - ML model performance and confidence tracking
  - Operational health monitoring with alerts

  ## Features

  - **Live Updates**: Real-time WebSocket streaming of all metrics
  - **Interactive Controls**: Full crawl lifecycle management
  - **Visual Analytics**: Charts, graphs, and real-time statistics
  - **Evidence Tracking**: Complete audit trail visualization
  - **Alert System**: Real-time alerts for operational issues
  - **Export Capabilities**: Evidence and metrics export

  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.CoreComponents

  alias Prismatic.AutoCrawler.EvidenceLedger
  alias Prismatic.AutoCrawler.FetchSupervisor
  alias Prismatic.AutoCrawler.Planner

  require Logger

  # NOTE(PLAT-19007): AutoCrawler modules (Orchestrator, EvidenceLedger) pending
  # These will be integrated when the AutoCrawler supervision tree is complete

  # Update every 2 seconds
  @update_interval 2_000

  # Memory Safety CASCADE: Safe atom conversion whitelists
  @action_whitelist %{
    "pause" => :pause,
    "resume" => :resume,
    "abort" => :abort,
    "restart" => :restart
  }

  # NOTE: @priority_whitelist will be re-enabled when AutoCrawler.Orchestrator is available

  ## LiveView Implementation

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "autocrawler:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "autocrawler:alerts")

      # Schedule periodic updates
      Process.send_after(self(), :update_metrics, @update_interval)
    end

    socket =
      socket
      |> assign(:page_title, "AutoCrawler Dashboard")
      |> assign(:active_runs, [])
      |> assign(:system_stats, %{})
      |> assign(:ml_performance, %{})
      |> assign(:evidence_stats, %{})
      |> assign(:alerts, [])
      |> assign(:loading, true)

    socket =
      try do
        load_initial_data(socket)
      rescue
        e ->
          Logger.warning("AutoCrawler mount data load failed: #{inspect(e)}")
          socket
      end

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_filters(socket, params)}
  end

  @impl true
  def handle_event("start_crawl", %{"query" => _query, "config" => _config}, socket) do
    # NOTE(PLAT-19008): Enable when AutoCrawler.Orchestrator is available
    {:noreply, put_flash(socket, :warning, "AutoCrawler not yet available")}
  end

  @impl true
  def handle_event("control_run", %{"run_id" => _run_id, "action" => action}, socket) do
    # Memory Safety CASCADE: Use whitelist lookup instead of String.to_atom
    case Map.get(@action_whitelist, action) do
      nil ->
        {:noreply, put_flash(socket, :error, "Invalid action: #{action}")}

      _action_atom ->
        # NOTE(PLAT-19008): Enable when AutoCrawler.Orchestrator is available
        {:noreply, put_flash(socket, :warning, "AutoCrawler not yet available")}
    end
  end

  @impl true
  def handle_event("export_evidence", %{"run_id" => _run_id, "format" => _format}, socket) do
    # NOTE(PLAT-19009): Enable when AutoCrawler.EvidenceLedger is available
    {:noreply, put_flash(socket, :warning, "AutoCrawler not yet available")}
  end

  @impl true
  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :alerts, [])}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_metrics, @update_interval)

    {:noreply,
     socket
     |> update_system_metrics()
     |> update_ml_performance()
     |> update_evidence_stats()
     |> assign(:loading, false)}
  end

  @impl true
  def handle_info({:autocrawler_update, update_data}, socket) do
    {:noreply, handle_real_time_update(socket, update_data)}
  end

  @impl true
  def handle_info({:autocrawler_alert, alert_data}, socket) do
    {:noreply, add_alert(socket, alert_data)}
  end

  ## Template

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen">
      <!-- Header -->
      <div class="bg-white/[0.03]">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between h-16">
            <div class="flex items-center">
              <h1 class="text-xl font-semibold text-white">
                AutoCrawler Dashboard
              </h1>
              <div class="ml-4">
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  system_status_class(@system_stats)
                ]}>
                  <span class="w-2 h-2 bg-current rounded-full mr-1.5"></span>
                  {system_status_text(@system_stats)}
                </span>
              </div>
            </div>
            
    <!-- Controls -->
            <div class="flex items-center space-x-4">
              <button
                phx-click={show_modal("start-crawl-modal")}
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
              >
                <.icon name="hero-play" class="w-4 h-4 mr-2" /> Start Crawl
              </button>

              <button
                phx-click="clear_alerts"
                class="inline-flex items-center px-3 py-2 border border-white/10 rounded-md text-sm font-medium text-gray-300 bg-white hover:bg-white/5"
              >
                <.icon name="hero-bell-slash" class="w-4 h-4 mr-1" /> Clear Alerts
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Loading State -->
      <div :if={@loading} class="flex items-center justify-center h-64">
        <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
      </div>
      
    <!-- Main Dashboard -->
      <div :if={!@loading} class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Alerts -->
        <.alert_section alerts={@alerts} />
        
    <!-- Active Runs Section -->
        <div class="mb-8">
          <h2 class="text-lg font-medium text-white mb-4">Active Crawl Runs</h2>
          <.active_runs_grid runs={@active_runs} />
        </div>
        
    <!-- Metrics Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
          <!-- System Performance -->
          <.system_performance_card stats={@system_stats} />
          
    <!-- ML Performance -->
          <.ml_performance_card performance={@ml_performance} />
          
    <!-- Evidence & Quality -->
          <.evidence_quality_card stats={@evidence_stats} />
          
    <!-- Real-time Metrics -->
          <.realtime_metrics_card />
        </div>
        
    <!-- Evidence Timeline -->
        <div class="mt-8">
          <h2 class="text-lg font-medium text-white mb-4">Evidence Timeline</h2>
          <.evidence_timeline_chart />
        </div>
      </div>
      
    <!-- Modals -->
      <.modal id="start-crawl-modal">
        <.start_crawl_form />
      </.modal>
    </div>
    """
  end

  ## Component Functions

  defp alert_section(assigns) do
    ~H"""
    <div :if={!Enum.empty?(@alerts)} class="mb-6">
      <div class="rounded-md bg-yellow-50 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-exclamation-triangle" class="h-5 w-5 text-yellow-400" />
          </div>
          <div class="ml-3 flex-1">
            <h3 class="text-sm font-medium text-yellow-800">System Alerts</h3>
            <div class="mt-2 text-sm text-yellow-700">
              <ul class="list-disc list-inside space-y-1">
                <li :for={alert <- @alerts}>
                  {alert.message}
                  <span class="text-xs text-yellow-600">({alert.timestamp})</span>
                </li>
              </ul>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp active_runs_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
      <div :for={run <- @runs} class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.run_status_icon status={run.status} />
            </div>
            <div class="ml-3 w-0 flex-1">
              <dl class="text-sm">
                <dt class="text-gray-500 truncate">Run ID</dt>
                <dd class="font-medium text-white">{run.run_id}</dd>
              </dl>
            </div>
          </div>
          
    <!-- Progress Bar -->
          <div class="mt-4">
            <div class="flex items-center justify-between text-sm">
              <span class="text-gray-500">Progress</span>
              <span class="text-white">{run.progress}%</span>
            </div>
            <div class="mt-1 bg-white/10 rounded-full h-2">
              <div
                class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                style={"width: #{run.progress}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Stats -->
          <dl class="mt-4 grid grid-cols-1 sm:grid-cols-2 gap-x-4">
            <div>
              <dt class="text-xs text-gray-500">URLs Crawled</dt>
              <dd class="text-sm font-medium text-white">{run.urls_crawled}</dd>
            </div>
            <div>
              <dt class="text-xs text-gray-500">Success Rate</dt>
              <dd class="text-sm font-medium text-white">{run.success_rate}%</dd>
            </div>
          </dl>
          
    <!-- Controls -->
          <div class="mt-4 flex space-x-2">
            <button
              :if={run.status in [:running, :paused]}
              phx-click="control_run"
              phx-value-run_id={run.run_id}
              phx-value-action={if run.status == :running, do: "pause", else: "resume"}
              class="flex-1 bg-gray-100 hover:bg-gray-200 text-gray-300 px-3 py-1 rounded text-xs font-medium"
            >
              {if run.status == :running, do: "Pause", else: "Resume"}
            </button>

            <button
              phx-click="control_run"
              phx-value-run_id={run.run_id}
              phx-value-action="abort"
              class="flex-1 bg-red-100 hover:bg-red-200 text-red-700 px-3 py-1 rounded text-xs font-medium"
            >
              Abort
            </button>

            <button
              phx-click="export_evidence"
              phx-value-run_id={run.run_id}
              phx-value-format="json"
              class="flex-1 bg-green-100 hover:bg-green-200 text-green-700 px-3 py-1 rounded text-xs font-medium"
            >
              Export
            </button>
          </div>
        </div>
      </div>
      
    <!-- Empty State -->
      <div :if={Enum.empty?(@runs)} class="col-span-full">
        <div class="text-center py-12">
          <.icon name="hero-rectangle-stack" class="mx-auto h-12 w-12 text-gray-400" />
          <h3 class="mt-2 text-sm font-medium text-white">No active crawl runs</h3>
          <p class="mt-1 text-sm text-gray-500">Start a new crawl to see activity here.</p>
        </div>
      </div>
    </div>
    """
  end

  defp system_performance_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-white mb-4">
          System Performance
        </h3>

        <dl class="grid grid-cols-1 gap-5 lg:grid-cols-2">
          <div class="px-4 py-5 bg-white/[0.03] rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Fetch Workers</dt>
            <dd class="mt-1 text-3xl font-semibold text-white">
              {Map.get(@stats, :active_workers, 0)}
            </dd>
          </div>

          <div class="px-4 py-5 bg-white/[0.03] rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Queue Size</dt>
            <dd class="mt-1 text-3xl font-semibold text-white">
              {Map.get(@stats, :queue_size, 0)}
            </dd>
          </div>

          <div class="px-4 py-5 bg-white/[0.03] rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Success Rate</dt>
            <dd class="mt-1 text-3xl font-semibold text-green-600">
              {Map.get(@stats, :success_rate, "0.0")}%
            </dd>
          </div>

          <div class="px-4 py-5 bg-white/[0.03] rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Avg Response</dt>
            <dd class="mt-1 text-3xl font-semibold text-white">
              {Map.get(@stats, :avg_response_time, 0)}ms
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp ml_performance_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-white mb-4">
          ML Model Performance
        </h3>
        
    <!-- Page Classifier -->
        <div class="mb-6">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-300">Page Classification</h4>
            <span class="text-sm text-green-600 font-medium">
              {get_in(@performance, [:page_classifier, :accuracy]) || "N/A"}% accuracy
            </span>
          </div>
          <div class="mt-2 bg-white/10 rounded-full h-2">
            <div
              class="bg-green-500 h-2 rounded-full"
              style={"width: #{get_in(@performance, [:page_classifier, :accuracy]) || 0}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Relevance Scorer -->
        <div class="mb-6">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-300">Relevance Scoring</h4>
            <span class="text-sm text-blue-600 font-medium">
              {get_in(@performance, [:relevance_scorer, :avg_confidence]) || "N/A"} avg confidence
            </span>
          </div>
          <div class="mt-2 bg-white/10 rounded-full h-2">
            <div
              class="bg-blue-500 h-2 rounded-full"
              style={"width: #{(get_in(@performance, [:relevance_scorer, :avg_confidence]) || 0) * 100}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Template Clustering -->
        <div>
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-300">Template Clustering</h4>
            <span class="text-sm text-purple-600 font-medium">
              {get_in(@performance, [:template_clustering, :duplicate_rate]) || "N/A"}% duplicates
            </span>
          </div>
          <div class="mt-2 grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
            <div>
              <span class="text-gray-500">Templates: </span>
              <span class="font-medium">{get_in(@performance, [:template_clustering, :active_templates]) || 0}</span>
            </div>
            <div>
              <span class="text-gray-500">Avg Cluster: </span>
              <span class="font-medium">{get_in(@performance, [:template_clustering, :avg_cluster_size]) || 0}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp evidence_quality_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-white mb-4">
          Evidence & Quality
        </h3>

        <dl class="grid grid-cols-1 gap-5">
          <div class="px-4 py-5 bg-gradient-to-r from-green-50 to-blue-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500">Evidence Objects</dt>
            <dd class="mt-1 text-2xl font-semibold text-white">
              {Map.get(@stats, :total_evidence_objects, 0)}
            </dd>
            <div class="mt-2 text-xs text-gray-500">
              Integrity: {Map.get(@stats, :integrity_success_rate, "100.0")}%
            </div>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div class="text-center">
              <div class="text-2xl font-bold text-green-600">
                {Map.get(@stats, :avg_confidence_score, "0.0")}
              </div>
              <div class="text-sm text-gray-500">Avg Confidence</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-blue-600">
                {Map.get(@stats, :verified_chains, 0)}
              </div>
              <div class="text-sm text-gray-500">Verified Chains</div>
            </div>
          </div>

          <div class="border-t pt-4">
            <h4 class="text-sm font-medium text-gray-300 mb-2">Evidence Types</h4>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
              <div class="flex justify-between">
                <span class="text-gray-500">Source:</span>
                <span class="font-medium">{get_in(@stats, [:evidence_by_type, :source]) || 0}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Processing:</span>
                <span class="font-medium">{get_in(@stats, [:evidence_by_type, :processing]) || 0}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Decision:</span>
                <span class="font-medium">{get_in(@stats, [:evidence_by_type, :decision]) || 0}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Quality:</span>
                <span class="font-medium">{get_in(@stats, [:evidence_by_type, :quality]) || 0}</span>
              </div>
            </div>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp realtime_metrics_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-white mb-4">
          Real-time Activity
        </h3>

        <div id="realtime-chart" class="h-48" phx-hook="RealtimeChart">
          <!-- Chart will be rendered by JavaScript hook -->
          <div class="flex items-center justify-center h-full text-gray-400">
            <div class="text-center">
              <.icon name="hero-chart-bar" class="mx-auto h-8 w-8 mb-2" />
              <p class="text-sm">Loading real-time data...</p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp evidence_timeline_chart(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <div id="evidence-timeline" class="h-64" phx-hook="EvidenceTimeline">
          <!-- Timeline will be rendered by JavaScript hook -->
          <div class="flex items-center justify-center h-full text-gray-400">
            <div class="text-center">
              <.icon name="hero-clock" class="mx-auto h-8 w-8 mb-2" />
              <p class="text-sm">Loading evidence timeline...</p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp start_crawl_form(assigns) do
    ~H"""
    <div>
      <h3 class="text-lg font-medium text-white mb-4">Start New Crawl</h3>

      <.simple_form :let={f} for={%{}} as={:crawl} phx-submit="start_crawl">
        <.input
          field={Map.get(f, :query)}
          type="text"
          label="Search Query"
          placeholder="Enter search query or starting URLs"
        />

        <.input
          field={Map.get(f, :max_pages)}
          type="number"
          label="Max Pages"
          value="1000"
          min="10"
          max="10000"
        />

        <.input
          field={Map.get(f, :max_depth)}
          type="number"
          label="Max Depth"
          value="5"
          min="1"
          max="10"
        />

        <.input
          field={Map.get(f, :priority)}
          type="select"
          label="Priority"
          options={[{"High", "high"}, {"Normal", "normal"}, {"Low", "low"}]}
          value="normal"
        />

        <:actions>
          <.button type="submit" class="w-full">
            Start Crawl
          </.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  ## Helper Functions

  defp run_status_icon(%{status: status} = assigns) do
    assigns = assign(assigns, :icon_class, run_status_icon_class(status))

    ~H"""
    <div class={["flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center", @icon_class]}>
      <.icon name={run_status_icon_name(@status)} class="w-4 h-4" />
    </div>
    """
  end

  defp run_status_icon_class(:running), do: "bg-green-500/10 text-green-300"
  defp run_status_icon_class(:paused), do: "bg-yellow-500/10 text-yellow-300"
  defp run_status_icon_class(:completed), do: "bg-blue-500/10 text-blue-300"
  defp run_status_icon_class(:failed), do: "bg-red-500/10 text-red-300"
  defp run_status_icon_class(:aborted), do: "bg-gray-500/10 text-gray-300"
  defp run_status_icon_class(_), do: "bg-gray-500/10 text-gray-400"

  defp run_status_icon_name(:running), do: "hero-play"
  defp run_status_icon_name(:paused), do: "hero-pause"
  defp run_status_icon_name(:completed), do: "hero-check"
  defp run_status_icon_name(:failed), do: "hero-x-mark"
  defp run_status_icon_name(:aborted), do: "hero-stop"
  defp run_status_icon_name(_), do: "hero-question-mark-circle"

  defp system_status_class(stats) do
    case system_health(stats) do
      :healthy -> "bg-green-500/10 text-green-300"
      :warning -> "bg-yellow-500/10 text-yellow-300"
      :critical -> "bg-red-500/10 text-red-300"
      _ -> "bg-gray-500/10 text-gray-300"
    end
  end

  defp system_status_text(stats) do
    case system_health(stats) do
      :healthy -> "System Healthy"
      :warning -> "Performance Issues"
      :critical -> "Critical Issues"
      _ -> "Unknown Status"
    end
  end

  defp system_health(stats) do
    success_rate = Map.get(stats, :success_rate, 0.0)
    active_workers = Map.get(stats, :active_workers, 0)

    cond do
      success_rate < 50.0 or active_workers == 0 -> :critical
      success_rate < 80.0 -> :warning
      true -> :healthy
    end
  end

  ## Private Functions

  defp load_initial_data(socket) do
    socket
    |> update_active_runs()
    |> update_system_metrics()
    |> update_ml_performance()
    |> update_evidence_stats()
  end

  defp update_active_runs(socket) do
    # NOTE(PLAT-19010): Integrate with AutoCrawler.Orchestrator when supervision tree is complete
    # Returns empty list until AutoCrawler.Orchestrator supervision tree is complete (PLAT-19010)
    assign(socket, :active_runs, [])
  end

  defp update_system_metrics(socket) do
    stats = %{
      active_workers: get_active_workers_count(),
      queue_size: get_queue_size(),
      success_rate: get_system_success_rate(),
      avg_response_time: get_avg_response_time()
    }

    assign(socket, :system_stats, stats)
  end

  defp update_ml_performance(socket) do
    performance = %{
      page_classifier: get_page_classifier_stats(),
      relevance_scorer: get_relevance_scorer_stats(),
      template_clustering: get_template_clustering_stats()
    }

    assign(socket, :ml_performance, performance)
  end

  defp update_evidence_stats(socket) do
    stats = get_evidence_ledger_stats()
    assign(socket, :evidence_stats, stats)
  end

  defp apply_filters(socket, _params) do
    # Apply URL parameter filters
    socket
  end

  defp handle_real_time_update(socket, update_data) do
    case update_data.type do
      :run_status_update ->
        socket
        |> update_active_runs()
        |> push_event("run_update", update_data)

      :metrics_update ->
        socket
        |> update_system_metrics()
        |> push_event("metrics_update", update_data)

      _ ->
        socket
    end
  end

  defp add_alert(socket, alert_data) do
    alert = %{
      id: alert_data.id,
      type: alert_data.type,
      message: alert_data.message,
      timestamp: alert_data.timestamp,
      severity: alert_data.severity
    }

    current_alerts = socket.assigns.alerts
    # Keep last 10 alerts
    updated_alerts = Enum.take([alert | current_alerts], 10)

    assign(socket, :alerts, updated_alerts)
  end

  ## Stats Helper Functions
  # NOTE: API Integration Functions (start_crawl_run, control_crawl_run, export_run_evidence)
  # will be added when AutoCrawler.Orchestrator and EvidenceLedger are complete

  defp get_active_workers_count do
    case GenServer.whereis(FetchSupervisor) do
      nil ->
        0

      supervisor ->
        stats = FetchSupervisor.get_stats(supervisor)
        stats.active_workers
    end
  rescue
    _ -> 0
  catch
    :exit, _ -> 0
  end

  defp get_queue_size do
    case GenServer.whereis(Planner) do
      nil ->
        0

      planner ->
        stats = Planner.get_stats(planner)
        stats.queue_stats.queue_size
    end
  rescue
    _ -> 0
  catch
    :exit, _ -> 0
  end

  defp get_system_success_rate do
    case GenServer.whereis(FetchSupervisor) do
      nil ->
        0.0

      supervisor ->
        stats = FetchSupervisor.get_stats(supervisor)

        if stats.total_requests > 0 do
          stats.successful_requests / stats.total_requests
        else
          0.0
        end
    end
  rescue
    _ -> 0.0
  catch
    :exit, _ -> 0.0
  end

  defp get_avg_response_time do
    case GenServer.whereis(FetchSupervisor) do
      nil ->
        0

      supervisor ->
        stats = FetchSupervisor.get_stats(supervisor)
        round(stats.avg_response_time_ms)
    end
  rescue
    _ -> 0
  catch
    :exit, _ -> 0
  end

  defp get_page_classifier_stats do
    # NOTE: PageClassifier not yet implemented in AutoCrawler modules
    # Return default stats for now - this would be implemented later
    %{accuracy: 0, inferences_made: 0, avg_inference_time: 0}
  end

  defp get_relevance_scorer_stats do
    # NOTE: RelevanceScorer not yet implemented in AutoCrawler modules
    # Return default stats for now - this would be implemented later
    %{avg_confidence: 0.0, scores_computed: 0, cache_hits: 0}
  end

  defp get_template_clustering_stats do
    # NOTE: TemplateClustering not yet implemented in AutoCrawler modules
    # Return default stats for now - this would be implemented later
    %{active_templates: 0, duplicate_rate: 0.0, avg_cluster_size: 0.0}
  end

  defp get_evidence_ledger_stats do
    case GenServer.whereis(EvidenceLedger) do
      nil ->
        %{
          total_evidence_objects: 0,
          evidence_by_type: %{},
          avg_confidence_score: 0.0,
          integrity_success_rate: 100.0,
          verified_chains: 0
        }

      ledger ->
        stats = EvidenceLedger.get_stats(ledger)

        %{
          total_evidence_objects: stats.total_evidence_objects,
          evidence_by_type: stats.evidence_by_type,
          avg_confidence_score: stats.avg_confidence_score,
          integrity_success_rate:
            if stats.verification_requests > 0 do
              (1.0 - stats.integrity_failures / stats.verification_requests) * 100.0
            else
              100.0
            end,
          verified_chains: stats.verification_requests
        }
    end
  rescue
    _ ->
      %{
        total_evidence_objects: 0,
        evidence_by_type: %{},
        avg_confidence_score: 0.0,
        integrity_success_rate: 100.0,
        verified_chains: 0
      }
  catch
    :exit, _ ->
      %{
        total_evidence_objects: 0,
        evidence_by_type: %{},
        avg_confidence_score: 0.0,
        integrity_success_rate: 100.0,
        verified_chains: 0
      }
  end
end
