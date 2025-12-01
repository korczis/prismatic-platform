defmodule PrismaticWeb.PromptQueueDashboardLive do
  @moduledoc """
  Real-time monitoring dashboard for Durable PromptQueue.

  Displays live metrics:
  - Queue status counts (queued, running, succeeded, failed, cancelled)
  - ETS cache size
  - Throughput and latency metrics
  - Historical trends with Chart.js visualization

  ## One-Click Demo Feature (Mission D1)

  Includes integrated demo functionality:
  - "Run Demo" button for instant demonstration
  - Executes deterministic seed scenario with 3 sample prompts
  - Real-time timeline visualization of execution steps
  - Live scoring metrics display (success rate, latency, cost)
  - Individual step scores with quality assessment
  - Time-to-value target: <90 seconds

  ## Demo Components

  - **Demo Button**: Triggers execution with loading state
  - **Timeline Display**: Vertical list of execution steps with metrics
  - **Scoring Cards**: 3 key metrics (success rate, avg latency, total cost)
  - **Individual Scores**: Per-step quality scores from Prismatic.Prompts.Scorer

  Route: `/queue/dashboard`
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Prompts.PromptQueue

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to queue telemetry events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "prompt_queue:telemetry")

      # Start periodic updates every 2 seconds
      :timer.send_interval(2000, self(), :update_queue_dashboard)
    end

    socket =
      socket
      |> assign(:page_title, "Prompt Queue Dashboard")
      |> assign(:current_page, :queue_dashboard)
      |> assign(:queue_stats, get_queue_stats())
      |> assign(:execution_history, get_execution_history())
      |> assign(:chart_data, initialize_chart_data())
      |> assign(:selected_execution, nil)
      |> assign(:demo_running, false)
      |> assign(:demo_timeline, [])
      |> assign(:demo_scores, nil)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_demo", _params, socket) do
    # Execute demo scenario asynchronously
    socket = assign(socket, :demo_running, true)

    Task.start(fn ->
      case PrismaticWeb.Live.DemoScenarios.Default.execute() do
        {:ok, result} ->
          send(self(), {:demo_complete, result})

        {:error, reason} ->
          send(self(), {:demo_error, reason})
      end
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_queue_dashboard, socket) do
    # Real-time updates for dashboard
    updated_stats = get_queue_stats()
    updated_history = get_execution_history()

    updated_socket =
      socket
      |> assign(:queue_stats, updated_stats)
      |> assign(:execution_history, updated_history)
      |> update_chart_data(updated_stats)

    # Push Chart.js updates for queue activity
    updated_socket =
      push_event(updated_socket, "update_queue_charts", %{
        stats: updated_stats,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
      })

    # Push score trending data (A3: Visualization)
    score_data = extract_score_trending_data(updated_history)

    updated_socket =
      push_event(updated_socket, "update_score_trending", %{
        scores: score_data
      })

    {:noreply, updated_socket}
  end

  @impl true
  def handle_info({:queue_telemetry, _event_data}, socket) do
    # Handle real-time telemetry events from queue operations
    {:noreply, socket}
  end

  @impl true
  def handle_info({:demo_complete, result}, socket) do
    socket =
      socket
      |> assign(:demo_running, false)
      |> assign(:demo_timeline, result.timeline)
      |> assign(:demo_scores, result.scores)
      |> push_event("demo_complete", %{
        timeline: result.timeline,
        scores: result.scores
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:demo_error, reason}, socket) do
    socket =
      socket
      |> assign(:demo_running, false)
      |> put_flash(:error, "Demo failed: #{inspect(reason)}")

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.live_component
      module={PrismaticWeb.Components.Navigation}
      id="navigation"
      current_page={:queue_dashboard}
      current_path="/queue/dashboard"
      page_title="Prompt Queue Dashboard"
    />

    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 py-8">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header -->
        <div class="mb-8">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🚀 Prompt Queue Dashboard
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-400">
                Real-time monitoring of durable prompt queue with Postgres persistence
              </p>
            </div>
            
    <!-- Demo Button -->
            <div class="mt-4 sm:mt-0">
              <button
                phx-click="run_demo"
                disabled={@demo_running}
                class="inline-flex items-center px-5 py-2.5 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 disabled:bg-gray-400 disabled:cursor-not-allowed dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
              >
                <%= if @demo_running do %>
                  <svg
                    class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 24 24"
                  >
                    <circle
                      class="opacity-25"
                      cx="12"
                      cy="12"
                      r="10"
                      stroke="currentColor"
                      stroke-width="4"
                    >
                    </circle>
                    <path
                      class="opacity-75"
                      fill="currentColor"
                      d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                    >
                    </path>
                  </svg>
                  Running Demo...
                <% else %>
                  <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                    >
                    </path>
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                    >
                    </path>
                  </svg>
                  Run Demo
                <% end %>
              </button>
            </div>
          </div>
        </div>
        
    <!-- Queue Status Cards -->
        <div class="grid grid-cols-1 md:grid-cols-3 lg:grid-cols-5 gap-6 mb-8">
          {render_status_card(assigns, "Queued", @queue_stats["queued"] || 0, "bg-blue-500")}
          {render_status_card(assigns, "Running", @queue_stats["running"] || 0, "bg-yellow-500")}
          {render_status_card(assigns, "Succeeded", @queue_stats["succeeded"] || 0, "bg-green-500")}
          {render_status_card(assigns, "Failed", @queue_stats["failed"] || 0, "bg-red-500")}
          {render_status_card(assigns, "Cancelled", @queue_stats["cancelled"] || 0, "bg-gray-500")}
        </div>
        
    <!-- Demo Results Section -->
        <%= if not Enum.empty?(@demo_timeline) do %>
          <div class="mb-8 space-y-6">
            <!-- Demo Scoring Metrics -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
              <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
                🎯 Demo Scoring Metrics
              </h2>
              <%= if @demo_scores do %>
                <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
                  <!-- Success Rate -->
                  <div class="text-center">
                    <div class="text-4xl font-bold text-green-600 dark:text-green-400 mb-2">
                      {Float.round(@demo_scores.overall.success_rate, 1)}%
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-400">
                      Success Rate
                    </div>
                  </div>
                  
    <!-- Average Latency -->
                  <div class="text-center">
                    <div class="text-4xl font-bold text-blue-600 dark:text-blue-400 mb-2">
                      {@demo_scores.overall.avg_latency_ms}ms
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-400">
                      Avg Latency
                    </div>
                  </div>
                  
    <!-- Total Cost -->
                  <div class="text-center">
                    <div class="text-4xl font-bold text-purple-600 dark:text-purple-400 mb-2">
                      ${@demo_scores.overall.total_cost_cents}
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-400">
                      Total Cost
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Demo Timeline Visualization -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
              <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
                🔄 Demo Execution Timeline
              </h2>
              <div class="space-y-4">
                <%= for step <- @demo_timeline do %>
                  <div class="flex items-start gap-4 p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                    <!-- Step Number -->
                    <div class="flex-shrink-0 w-10 h-10 bg-blue-600 text-white rounded-full flex items-center justify-center font-bold">
                      {step.step}
                    </div>
                    
    <!-- Step Details -->
                    <div class="flex-grow">
                      <div class="flex items-center justify-between mb-2">
                        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                          {step.action}
                        </h3>
                        {render_status_badge(step.status)}
                      </div>

                      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Latency:</span>
                          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
                            {step.latency_ms}ms
                          </span>
                        </div>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Tokens:</span>
                          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
                            {step.metrics.tokens_used}/{step.metrics.tokens_requested}
                          </span>
                        </div>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Cost:</span>
                          <span class="ml-1 font-semibold text-gray-900 dark:text-white">
                            ${Float.round(step.metrics.cost_cents, 2)}
                          </span>
                        </div>
                        <div>
                          <span class="text-gray-600 dark:text-gray-400">Score:</span>
                          <%= if @demo_scores && @demo_scores.individual do %>
                            <% score =
                              Enum.find(@demo_scores.individual, fn s -> s.step == step.step end) %>
                            <%= if score do %>
                              <span class="ml-1 font-semibold {Prismatic.Prompts.Scorer.score_color_class(score.overall_score)}">
                                {Float.round(score.overall_score, 1)}
                              </span>
                            <% end %>
                          <% end %>
                        </div>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Cache Info Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            💾 ETS Cache
          </h2>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
            {Map.get(@queue_stats, :cache_size) || 0} items
          </div>
          <p class="text-sm text-gray-600 dark:text-gray-400 mt-2">
            In-memory cache for fast access
          </p>
        </div>
        
    <!-- Chart.js Visualizations (A3: Export + Visualization) -->
        <!-- Queue Activity Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            📈 Queue Activity Over Time
          </h2>
          <canvas id="queue-activity-chart" phx-hook="QueueActivityChart" class="w-full h-64"></canvas>
        </div>
        
    <!-- Score Trending Chart (A3) -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            🎯 Quality Score Trending (Last 20 Executions)
          </h2>
          <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
            Track execution quality over time. Higher scores indicate better performance across latency, reliability, token efficiency, and cost metrics.
          </p>
          <canvas
            id="queue-score-trending-chart"
            phx-hook="QueueScoreTrendingChart"
            class="w-full h-64"
          >
          </canvas>
        </div>
        
    <!-- Execution History (A1: Replay Minimal Loop + A3: Export/Visualization) -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <!-- Header with Export Buttons -->
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between mb-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4 sm:mb-0">
              🔄 Execution History (Last 50)
            </h2>
            
    <!-- Export Buttons (A3) -->
            <div class="flex gap-3">
              <a
                href="/api/queue/export.json?limit=1000"
                target="_blank"
                class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  >
                  </path>
                </svg>
                Export JSON
              </a>
              <a
                href="/api/queue/export.csv?limit=1000"
                target="_blank"
                class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  >
                  </path>
                </svg>
                Export CSV
              </a>
            </div>
          </div>

          <%= if Enum.empty?(@execution_history) do %>
            <div class="text-center py-8 text-gray-500 dark:text-gray-400">
              No executions yet. Start running prompts to see history here.
            </div>
          <% else %>
            <div class="overflow-x-auto">
              <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
                <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                  <tr>
                    <th scope="col" class="px-6 py-3">UUID</th>
                    <th scope="col" class="px-6 py-3">Source</th>
                    <th scope="col" class="px-6 py-3">Client</th>
                    <th scope="col" class="px-6 py-3">Status</th>
                    <th scope="col" class="px-6 py-3">Score</th>
                    <th scope="col" class="px-6 py-3">Priority</th>
                    <th scope="col" class="px-6 py-3">Runs</th>
                    <th scope="col" class="px-6 py-3">Created</th>
                    <th scope="col" class="px-6 py-3">Duration</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for item <- @execution_history do %>
                    <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700">
                      <td class="px-6 py-4 font-mono text-xs">
                        {String.slice(item.uuid, 0..7)}
                      </td>
                      <td class="px-6 py-4">{item.source}</td>
                      <td class="px-6 py-4">{item.client}</td>
                      <td class="px-6 py-4">
                        {render_status_badge(item.status)}
                      </td>
                      <td class="px-6 py-4">
                        {render_score_badge(item.runs)}
                      </td>
                      <td class="px-6 py-4">{item.priority}</td>
                      <td class="px-6 py-4 text-center">
                        {length(item.runs || [])}
                      </td>
                      <td class="px-6 py-4 text-xs">
                        {format_timestamp(item.inserted_at)}
                      </td>
                      <td class="px-6 py-4">
                        {format_duration(item.runs)}
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp get_queue_stats do
    PromptQueue.stats()
  end

  defp initialize_chart_data do
    %{
      labels: [],
      queued: [],
      running: [],
      succeeded: [],
      failed: []
    }
  end

  # PLAT-2014: ✅ COMPLETED - Implement chart data accumulation for historical trends
  defp update_chart_data(socket, stats) do
    chart_data = Map.get(socket.assigns, :chart_data) || initialize_chart_data()
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)

    # Add new data points (keep last 60 points for last 2 minutes at 2s intervals)
    updated_chart_data = %{
      labels: Enum.take([timestamp | chart_data.labels], 60),
      queued: Enum.take([Map.get(stats, :queued, 0) | chart_data.queued], 60),
      running: Enum.take([Map.get(stats, :running, 0) | chart_data.running], 60),
      succeeded: Enum.take([Map.get(stats, :succeeded, 0) | chart_data.succeeded], 60),
      failed: Enum.take([Map.get(stats, :failed, 0) | chart_data.failed], 60)
    }

    assign(socket, :chart_data, updated_chart_data)
  end

  defp render_status_card(assigns, label, count, color_class) do
    icon = get_status_icon(label)

    assigns =
      assigns
      |> assign(:label, label)
      |> assign(:count, count)
      |> assign(:color_class, color_class)
      |> assign(:icon, icon)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
      <div class={"w-12 h-12 rounded-full #{@color_class} flex items-center justify-center mb-4"}>
        <span class="text-2xl text-white">
          {@icon}
        </span>
      </div>
      <h3 class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-2">
        {@label}
      </h3>
      <div class="text-3xl font-bold text-gray-900 dark:text-white">
        {@count}
      </div>
    </div>
    """
  end

  defp get_status_icon("Queued"), do: "⏳"
  defp get_status_icon("Running"), do: "⚡"
  defp get_status_icon("Succeeded"), do: "✅"
  defp get_status_icon("Failed"), do: "❌"
  defp get_status_icon("Cancelled"), do: "🚫"
  defp get_status_icon(_), do: "❓"

  defp get_execution_history do
    PromptQueue.history(limit: 50)
  end

  defp render_status_badge(status) do
    {color_class, icon} =
      case status do
        "queued" -> {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300", "⏳"}
        "running" -> {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "⚡"}
        "succeeded" -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "✅"}
        "failed" -> {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "❌"}
        "cancelled" -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "🚫"}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "❓"}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">
      #{icon} #{String.upcase(status)}
    </span>
    """)
  end

  defp format_timestamp(datetime) do
    case datetime do
      %DateTime{} ->
        Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")

      %NaiveDateTime{} = naive ->
        naive
        |> DateTime.from_naive!("Etc/UTC")
        |> format_timestamp()

      _ ->
        "N/A"
    end
  end

  defp format_duration(runs) when is_list(runs) do
    case calculate_total_duration_ms(runs) do
      0 -> "-"
      duration_ms when duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms -> "#{Float.round(duration_ms / 1000, 2)}s"
    end
  end

  defp format_duration(_), do: "-"

  defp calculate_total_duration_ms(runs) do
    Enum.reduce(runs, 0, fn run, acc ->
      if run.started_at && run.finished_at do
        duration_ms = DateTime.diff(run.finished_at, run.started_at, :millisecond)
        acc + duration_ms
      else
        acc
      end
    end)
  end

  defp render_score_badge(runs) when is_list(runs) do
    score = extract_score_from_runs(runs)

    {color_class, badge_text} =
      case score do
        nil ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300", "N/A"}

        score when score >= 90 ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "#{Float.round(score, 1)} 🏆"}

        score when score >= 75 ->
          {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300", "#{Float.round(score, 1)} ✨"}

        score when score >= 60 ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "#{Float.round(score, 1)} 👍"}

        score when score >= 40 ->
          {"bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300", "#{Float.round(score, 1)} ⚠️"}

        score ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "#{Float.round(score, 1)} ❌"}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">
      #{badge_text}
    </span>
    """)
  end

  defp render_score_badge(_), do: Phoenix.HTML.raw("<span class=\"text-gray-500\">-</span>")

  defp extract_score_from_runs([]), do: nil

  defp extract_score_from_runs(runs) when is_list(runs) do
    # Get the most recent run's score
    runs
    |> Enum.reverse()
    |> Enum.find_value(fn run ->
      case run.metrics do
        %{"score" => score} when is_number(score) -> score
        %{score: score} when is_number(score) -> score
        _ -> nil
      end
    end)
  end

  defp extract_score_from_runs(_), do: nil

  defp extract_score_trending_data(history) when is_list(history) do
    # Extract score data from last 20 completed executions
    history
    |> Enum.filter(fn item ->
      item.status in ["succeeded", "failed"] && not is_nil(extract_score_from_runs(item.runs))
    end)
    |> Enum.take(20)
    |> Enum.map(fn item ->
      %{
        uuid: item.uuid,
        score: extract_score_from_runs(item.runs),
        timestamp: item.updated_at
      }
    end)
  end

  defp extract_score_trending_data(_), do: []
end
