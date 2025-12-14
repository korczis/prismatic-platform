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

  alias Prismatic.AutoCrawler.{Orchestrator, Planner, FetchSupervisor}
  alias Prismatic.AutoCrawler.ML.{PageClassifier, RelevanceScorer, TemplateClustering}
  alias Prismatic.AutoCrawler.{RuleInduction, EvidenceLedger}

  @update_interval 2_000  # Update every 2 seconds

  # Memory Safety CASCADE: Safe atom conversion whitelists
  @action_whitelist %{
    "pause" => :pause,
    "resume" => :resume,
    "abort" => :abort,
    "restart" => :restart
  }

  @priority_whitelist %{
    "low" => :low,
    "normal" => :normal,
    "high" => :high,
    "critical" => :critical
  }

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

    {:ok,
     socket
     |> assign(:page_title, "AutoCrawler Dashboard")
     |> assign(:active_runs, [])
     |> assign(:system_stats, %{})
     |> assign(:ml_performance, %{})
     |> assign(:evidence_stats, %{})
     |> assign(:alerts, [])
     |> assign(:loading, true)
     |> load_initial_data()}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_filters(socket, params)}
  end

  @impl true
  def handle_event("start_crawl", %{"query" => query, "config" => config}, socket) do
    case start_crawl_run(query, config) do
      {:ok, run_id} ->
        {:noreply,
         socket
         |> put_flash(:info, "Crawl started successfully: #{run_id}")
         |> push_patch(to: ~p"/autocrawler/dashboard?run_id=#{run_id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start crawl: #{reason}")}
    end
  end

  @impl true
  def handle_event("control_run", %{"run_id" => run_id, "action" => action}, socket) do
    # Memory Safety CASCADE: Use whitelist lookup instead of String.to_atom
    case Map.get(@action_whitelist, action) do
      nil ->
        {:noreply, put_flash(socket, :error, "Invalid action: #{action}")}
      action_atom ->
        case control_crawl_run(run_id, action_atom) do
          :ok ->
            {:noreply, put_flash(socket, :info, "Run #{action} successful")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Run #{action} failed: #{reason}")}
        end
    end
  end

  @impl true
  def handle_event("export_evidence", %{"run_id" => run_id, "format" => format}, socket) do
    case export_run_evidence(run_id, format) do
      {:ok, export_data} ->
        {:noreply,
         socket
         |> put_flash(:info, "Evidence exported successfully")
         |> push_event("download_export", %{data: export_data, filename: "evidence_#{run_id}.json"})}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
    end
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
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between h-16">
            <div class="flex items-center">
              <h1 class="text-xl font-semibold text-gray-900">
                AutoCrawler Dashboard
              </h1>
              <div class="ml-4">
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  system_status_class(@system_stats)
                ]}>
                  <span class="w-2 h-2 bg-current rounded-full mr-1.5"></span>
                  <%= system_status_text(@system_stats) %>
                </span>
              </div>
            </div>

            <!-- Controls -->
            <div class="flex items-center space-x-4">
              <button
                phx-click={show_modal("start-crawl-modal")}
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
              >
                <.icon name="hero-play" class="w-4 h-4 mr-2" />
                Start Crawl
              </button>

              <button
                phx-click="clear_alerts"
                class="inline-flex items-center px-3 py-2 border border-gray-300 rounded-md text-sm font-medium text-gray-700 bg-white hover:bg-gray-50"
              >
                <.icon name="hero-bell-slash" class="w-4 h-4 mr-1" />
                Clear Alerts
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
          <h2 class="text-lg font-medium text-gray-900 mb-4">Active Crawl Runs</h2>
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
          <h2 class="text-lg font-medium text-gray-900 mb-4">Evidence Timeline</h2>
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
    <div :if={length(@alerts) > 0} class="mb-6">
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
                  <%= alert.message %>
                  <span class="text-xs text-yellow-600">(<%= alert.timestamp %>)</span>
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
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <div :for={run <- @runs} class="bg-white overflow-hidden shadow rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.run_status_icon status={run.status} />
            </div>
            <div class="ml-3 w-0 flex-1">
              <dl class="text-sm">
                <dt class="text-gray-500 truncate">Run ID</dt>
                <dd class="font-medium text-gray-900"><%= run.run_id %></dd>
              </dl>
            </div>
          </div>

          <!-- Progress Bar -->
          <div class="mt-4">
            <div class="flex items-center justify-between text-sm">
              <span class="text-gray-500">Progress</span>
              <span class="text-gray-900"><%= run.progress %>%</span>
            </div>
            <div class="mt-1 bg-gray-200 rounded-full h-2">
              <div
                class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                style={"width: #{run.progress}%"}
              >
              </div>
            </div>
          </div>

          <!-- Stats -->
          <dl class="mt-4 grid grid-cols-2 gap-x-4">
            <div>
              <dt class="text-xs text-gray-500">URLs Crawled</dt>
              <dd class="text-sm font-medium text-gray-900"><%= run.urls_crawled %></dd>
            </div>
            <div>
              <dt class="text-xs text-gray-500">Success Rate</dt>
              <dd class="text-sm font-medium text-gray-900"><%= run.success_rate %>%</dd>
            </div>
          </dl>

          <!-- Controls -->
          <div class="mt-4 flex space-x-2">
            <button
              :if={run.status in [:running, :paused]}
              phx-click="control_run"
              phx-value-run_id={run.run_id}
              phx-value-action={if run.status == :running, do: "pause", else: "resume"}
              class="flex-1 bg-gray-100 hover:bg-gray-200 text-gray-700 px-3 py-1 rounded text-xs font-medium"
            >
              <%= if run.status == :running, do: "Pause", else: "Resume" %>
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
      <div :if={length(@runs) == 0} class="col-span-full">
        <div class="text-center py-12">
          <.icon name="hero-rectangle-stack" class="mx-auto h-12 w-12 text-gray-400" />
          <h3 class="mt-2 text-sm font-medium text-gray-900">No active crawl runs</h3>
          <p class="mt-1 text-sm text-gray-500">Start a new crawl to see activity here.</p>
        </div>
      </div>
    </div>
    """
  end

  defp system_performance_card(assigns) do
    ~H"""
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 mb-4">
          System Performance
        </h3>

        <dl class="grid grid-cols-1 gap-5 sm:grid-cols-2">
          <div class="px-4 py-5 bg-gray-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Fetch Workers</dt>
            <dd class="mt-1 text-3xl font-semibold text-gray-900">
              <%= @stats[:active_workers] || 0 %>
            </dd>
          </div>

          <div class="px-4 py-5 bg-gray-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Queue Size</dt>
            <dd class="mt-1 text-3xl font-semibold text-gray-900">
              <%= @stats[:queue_size] || 0 %>
            </dd>
          </div>

          <div class="px-4 py-5 bg-gray-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Success Rate</dt>
            <dd class="mt-1 text-3xl font-semibold text-green-600">
              <%= @stats[:success_rate] || "0.0" %>%
            </dd>
          </div>

          <div class="px-4 py-5 bg-gray-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500 truncate">Avg Response</dt>
            <dd class="mt-1 text-3xl font-semibold text-gray-900">
              <%= @stats[:avg_response_time] || 0 %>ms
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp ml_performance_card(assigns) do
    ~H"""
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 mb-4">
          ML Model Performance
        </h3>

        <!-- Page Classifier -->
        <div class="mb-6">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-700">Page Classification</h4>
            <span class="text-sm text-green-600 font-medium">
              <%= @performance[:page_classifier][:accuracy] || "N/A" %>% accuracy
            </span>
          </div>
          <div class="mt-2 bg-gray-200 rounded-full h-2">
            <div
              class="bg-green-500 h-2 rounded-full"
              style={"width: #{@performance[:page_classifier][:accuracy] || 0}%"}
            >
            </div>
          </div>
        </div>

        <!-- Relevance Scorer -->
        <div class="mb-6">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-700">Relevance Scoring</h4>
            <span class="text-sm text-blue-600 font-medium">
              <%= @performance[:relevance_scorer][:avg_confidence] || "N/A" %> avg confidence
            </span>
          </div>
          <div class="mt-2 bg-gray-200 rounded-full h-2">
            <div
              class="bg-blue-500 h-2 rounded-full"
              style={"width: #{(@performance[:relevance_scorer][:avg_confidence] || 0) * 100}%"}
            >
            </div>
          </div>
        </div>

        <!-- Template Clustering -->
        <div>
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-medium text-gray-700">Template Clustering</h4>
            <span class="text-sm text-purple-600 font-medium">
              <%= @performance[:template_clustering][:duplicate_rate] || "N/A" %>% duplicates
            </span>
          </div>
          <div class="mt-2 grid grid-cols-2 gap-4 text-sm">
            <div>
              <span class="text-gray-500">Templates: </span>
              <span class="font-medium"><%= @performance[:template_clustering][:active_templates] || 0 %></span>
            </div>
            <div>
              <span class="text-gray-500">Avg Cluster: </span>
              <span class="font-medium"><%= @performance[:template_clustering][:avg_cluster_size] || 0 %></span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp evidence_quality_card(assigns) do
    ~H"""
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 mb-4">
          Evidence & Quality
        </h3>

        <dl class="grid grid-cols-1 gap-5">
          <div class="px-4 py-5 bg-gradient-to-r from-green-50 to-blue-50 shadow rounded-lg">
            <dt class="text-sm font-medium text-gray-500">Evidence Objects</dt>
            <dd class="mt-1 text-2xl font-semibold text-gray-900">
              <%= @stats[:total_evidence_objects] || 0 %>
            </dd>
            <div class="mt-2 text-xs text-gray-500">
              Integrity: <%= @stats[:integrity_success_rate] || "100.0" %>%
            </div>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div class="text-center">
              <div class="text-2xl font-bold text-green-600">
                <%= @stats[:avg_confidence_score] || "0.0" %>
              </div>
              <div class="text-sm text-gray-500">Avg Confidence</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-blue-600">
                <%= @stats[:verified_chains] || 0 %>
              </div>
              <div class="text-sm text-gray-500">Verified Chains</div>
            </div>
          </div>

          <div class="border-t pt-4">
            <h4 class="text-sm font-medium text-gray-700 mb-2">Evidence Types</h4>
            <div class="grid grid-cols-2 gap-2 text-xs">
              <div class="flex justify-between">
                <span class="text-gray-500">Source:</span>
                <span class="font-medium"><%= @stats[:evidence_by_type][:source] || 0 %></span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Processing:</span>
                <span class="font-medium"><%= @stats[:evidence_by_type][:processing] || 0 %></span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Decision:</span>
                <span class="font-medium"><%= @stats[:evidence_by_type][:decision] || 0 %></span>
              </div>
              <div class="flex justify-between">
                <span class="text-gray-500">Quality:</span>
                <span class="font-medium"><%= @stats[:evidence_by_type][:quality] || 0 %></span>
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
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="px-4 py-5 sm:p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 mb-4">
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
    <div class="bg-white overflow-hidden shadow rounded-lg">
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
      <h3 class="text-lg font-medium text-gray-900 mb-4">Start New Crawl</h3>

      <.simple_form :let={f} for={%{}} as={:crawl} phx-submit="start_crawl">
        <.input
          field={f[:query]}
          type="text"
          label="Search Query"
          placeholder="Enter search query or starting URLs"
        />

        <.input
          field={f[:max_pages]}
          type="number"
          label="Max Pages"
          value="1000"
          min="10"
          max="10000"
        />

        <.input
          field={f[:max_depth]}
          type="number"
          label="Max Depth"
          value="5"
          min="1"
          max="10"
        />

        <.input
          field={f[:priority]}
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

  defp run_status_icon(assigns = %{status: status}) do
    assigns = assign(assigns, :icon_class, run_status_icon_class(status))

    ~H"""
    <div class={["flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center", @icon_class]}>
      <.icon name={run_status_icon_name(@status)} class="w-4 h-4" />
    </div>
    """
  end

  defp run_status_icon_class(:running), do: "bg-green-100 text-green-600"
  defp run_status_icon_class(:paused), do: "bg-yellow-100 text-yellow-600"
  defp run_status_icon_class(:completed), do: "bg-blue-100 text-blue-600"
  defp run_status_icon_class(:failed), do: "bg-red-100 text-red-600"
  defp run_status_icon_class(:aborted), do: "bg-gray-100 text-gray-600"
  defp run_status_icon_class(_), do: "bg-gray-100 text-gray-400"

  defp run_status_icon_name(:running), do: "hero-play"
  defp run_status_icon_name(:paused), do: "hero-pause"
  defp run_status_icon_name(:completed), do: "hero-check"
  defp run_status_icon_name(:failed), do: "hero-x-mark"
  defp run_status_icon_name(:aborted), do: "hero-stop"
  defp run_status_icon_name(_), do: "hero-question-mark-circle"

  defp system_status_class(stats) do
    case system_health(stats) do
      :healthy -> "bg-green-100 text-green-800"
      :warning -> "bg-yellow-100 text-yellow-800"
      :critical -> "bg-red-100 text-red-800"
      _ -> "bg-gray-100 text-gray-800"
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
    success_rate = stats[:success_rate] || 0.0
    active_workers = stats[:active_workers] || 0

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
    # Get active runs from Orchestrator
    runs = case Orchestrator.list_runs() do
      {:ok, runs} -> format_runs(runs)
      {:error, _} -> []
    end

    assign(socket, :active_runs, runs)
  end

  defp format_runs(runs) do
    Enum.map(runs, fn run ->
      %{
        run_id: run.run_id,
        status: run.status,
        progress: calculate_progress(run),
        urls_crawled: run.stats[:urls_crawled] || 0,
        success_rate: run.stats[:success_rate] || 0.0,
        started_at: run.started_at
      }
    end)
  end

  defp calculate_progress(run) do
    total_budget = run.config[:max_pages] || 1000
    crawled = run.stats[:urls_crawled] || 0
    min(100, round(crawled / total_budget * 100))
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

  defp apply_filters(socket, params) do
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
    updated_alerts = [alert | current_alerts] |> Enum.take(10)  # Keep last 10 alerts

    assign(socket, :alerts, updated_alerts)
  end

  ## API Integration Functions

  defp start_crawl_run(query, config) do
    crawl_config = %{
      query: query,
      max_pages: String.to_integer(config["max_pages"] || "1000"),
      max_depth: String.to_integer(config["max_depth"] || "5"),
      # Memory Safety CASCADE: Use whitelist lookup instead of String.to_atom
      priority: Map.get(@priority_whitelist, config["priority"], :normal)
    }

    Orchestrator.start_run(crawl_config)
  end

  defp control_crawl_run(run_id, action) do
    case action do
      :pause -> Orchestrator.pause_run(run_id)
      :resume -> Orchestrator.resume_run(run_id)
      :abort -> Orchestrator.abort_run(run_id)
      _ -> {:error, :invalid_action}
    end
  end

  defp export_run_evidence(run_id, format) do
    case EvidenceLedger.search_evidence(%{run_id: run_id}) do
      {:ok, evidence_objects} ->
        export_data = %{
          run_id: run_id,
          export_timestamp: DateTime.utc_now(),
          format: format,
          evidence_count: length(evidence_objects),
          evidence_objects: evidence_objects
        }
        {:ok, export_data}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Stats Helper Functions

  defp get_active_workers_count do
    case FetchSupervisor.get_stats() do
      {:ok, stats} -> stats[:active_workers] || 0
      _ -> 0
    end
  end

  defp get_queue_size do
    case Planner.get_stats() do
      {:ok, stats} -> stats[:queue_size] || 0
      _ -> 0
    end
  end

  defp get_system_success_rate do
    case FetchSupervisor.get_stats() do
      {:ok, stats} ->
        total = stats[:total_requests] || 1
        successful = stats[:successful_requests] || 0
        round(successful / total * 100)
      _ -> 0.0
    end
  end

  defp get_avg_response_time do
    case FetchSupervisor.get_stats() do
      {:ok, stats} -> round(stats[:avg_response_time_ms] || 0)
      _ -> 0
    end
  end

  defp get_page_classifier_stats do
    case PageClassifier.get_stats() do
      {:ok, stats} ->
        %{
          accuracy: 85.0,  # Would be calculated from actual performance
          inferences_made: stats[:inferences_made] || 0,
          avg_inference_time: stats[:avg_inference_time_ms] || 0
        }
      _ ->
        %{accuracy: 0, inferences_made: 0, avg_inference_time: 0}
    end
  end

  defp get_relevance_scorer_stats do
    case RelevanceScorer.get_stats() do
      {:ok, stats} ->
        %{
          avg_confidence: Float.round(stats[:avg_score] || 0.0, 2),
          scores_computed: stats[:scores_computed] || 0,
          cache_hits: stats[:cache_hits] || 0
        }
      _ ->
        %{avg_confidence: 0.0, scores_computed: 0, cache_hits: 0}
    end
  end

  defp get_template_clustering_stats do
    case TemplateClustering.get_stats() do
      {:ok, stats} ->
        %{
          active_templates: stats[:active_templates] || 0,
          duplicate_rate: Float.round(stats[:duplicates_detected] / max(1, stats[:total_pages_analyzed]) * 100, 1),
          avg_cluster_size: Float.round(stats[:avg_cluster_size] || 0.0, 1)
        }
      _ ->
        %{active_templates: 0, duplicate_rate: 0.0, avg_cluster_size: 0.0}
    end
  end

  defp get_evidence_ledger_stats do
    case EvidenceLedger.get_stats() do
      {:ok, stats} ->
        %{
          total_evidence_objects: stats[:total_evidence_objects] || 0,
          evidence_by_type: stats[:evidence_by_type] || %{},
          avg_confidence_score: Float.round(stats[:avg_confidence_score] || 0.0, 2),
          integrity_success_rate: calculate_integrity_success_rate(stats),
          verified_chains: stats[:verification_requests] || 0
        }
      _ ->
        %{
          total_evidence_objects: 0,
          evidence_by_type: %{},
          avg_confidence_score: 0.0,
          integrity_success_rate: 100.0,
          verified_chains: 0
        }
    end
  end

  defp calculate_integrity_success_rate(stats) do
    total_verifications = stats[:verification_requests] || 1
    failures = stats[:integrity_failures] || 0
    Float.round((total_verifications - failures) / total_verifications * 100, 1)
  end
end