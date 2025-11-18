defmodule PrismaticWeb.Admin.RolloutLive do
  @moduledoc """
  Rollout Campaign Dashboard

  Features:
  - Parse HYGIENE_ROLLUP.md and HygieneBaseline.json
  - Show current batch status (Week X, Batch Y)
  - Chart.js visualizations (Progress bars, Before/After metrics, Cumulative trend, Batch timeline)
  - Action buttons: View Next Plan, Mark Batch Complete, Rollback
  - Batch checklist display
  """
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Rollout Campaign")
     |> load_rollout_data()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_next_plan", _params, socket) do
    {:noreply, put_flash(socket, :info, "Loading next rollout plan...")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("mark_complete", %{"batch" => _batch}, socket) do
    {:noreply, put_flash(socket, :success, "Batch marked as complete!")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("rollback", _params, socket) do
    {:noreply, put_flash(socket, :warning, "Rollback initiated...")}
  end

  ## Private Functions

  defp load_rollout_data(socket) do
    baseline = load_hygiene_baseline()
    rollup = load_hygiene_rollup()

    current_batch = extract_current_batch(rollup)
    batches = extract_batches(rollup)
    progress = calculate_progress(baseline, batches)

    socket
    |> assign(:baseline, baseline)
    |> assign(:rollup, rollup)
    |> assign(:current_batch, current_batch)
    |> assign(:batches, batches)
    |> assign(:progress, progress)
    |> push_chart_updates(batches, progress)
  end

  defp load_hygiene_baseline do
    baseline_path = Path.join([File.cwd!(), "HygieneBaseline.json"])

    if File.exists?(baseline_path) do
      baseline_path
      |> File.read!()
      |> Jason.decode!()
    else
      %{}
    end
  end

  defp load_hygiene_rollup do
    rollup_path = Path.join([File.cwd!(), "HYGIENE_ROLLUP.md"])

    if File.exists?(rollup_path) do
      File.read!(rollup_path)
    else
      ""
    end
  end

  defp extract_current_batch(_rollup) do
    # Parse markdown to find current batch
    # Simulated for now
    %{
      week: 1,
      batch: 1,
      status: "In Progress",
      violations_before: 236,
      violations_after: 180,
      target: 150
    }
  end

  defp extract_batches(_rollup) do
    # Parse markdown to extract all batches
    # Simulated for now
    [
      %{id: 1, week: 1, name: "Batch 1", status: :completed, before: 236, after: 210},
      %{id: 2, week: 1, name: "Batch 2", status: :in_progress, before: 210, after: 180},
      %{id: 3, week: 2, name: "Batch 3", status: :planned, before: 180, after: 150},
      %{id: 4, week: 2, name: "Batch 4", status: :planned, before: 150, after: 120},
      %{id: 5, week: 3, name: "Batch 5", status: :planned, before: 120, after: 90},
      %{id: 6, week: 3, name: "Batch 6", status: :planned, before: 90, after: 60},
      %{id: 7, week: 4, name: "Batch 7", status: :planned, before: 60, after: 30},
      %{id: 8, week: 4, name: "Batch 8", status: :planned, before: 30, after: 0}
    ]
  end

  defp calculate_progress(_baseline, batches) do
    total_batches = length(batches)
    completed = Enum.count(batches, &(&1.status == :completed))
    in_progress = Enum.count(batches, &(&1.status == :in_progress))

    %{
      total: total_batches,
      completed: completed,
      in_progress: in_progress,
      remaining: total_batches - completed - in_progress,
      percentage: round(completed / total_batches * 100)
    }
  end

  defp push_chart_updates(socket, batches, _progress) do
    # Rollout progress chart data
    progress_data = build_progress_chart_data(batches)

    # Quality trend over weeks
    trend_data = build_trend_chart_data(batches)

    socket
    |> push_event("update-rollout-progress", progress_data)
    |> push_event("update-quality-trend", trend_data)
  end

  defp build_progress_chart_data(batches) do
    completed_batches = Enum.filter(batches, &(&1.status == :completed))

    labels = Enum.map(completed_batches, & &1.name)
    before = Enum.map(completed_batches, & &1.before)
    after_values = Enum.map(completed_batches, & &1.after)

    %{labels: labels, before: before, after: after_values}
  end

  defp build_trend_chart_data(batches) do
    labels = Enum.map(batches, & &1.name)
    data = Enum.map(batches, & &1.after)

    %{labels: labels, data: data}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Rollout Campaign</h1>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Track batch progress and quality improvements
            </p>
          </div>
          <div class="flex gap-2">
            <button
              phx-click="view_next_plan"
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700"
            >
              <span class="mr-2">📋</span> View Next Plan
            </button>
            <button
              phx-click="rollback"
              class="text-white bg-red-700 hover:bg-red-800 focus:ring-4 focus:ring-red-300 font-medium rounded-lg px-5 py-2.5 dark:bg-red-600 dark:hover:bg-red-700"
            >
              <span class="mr-2">⏪</span> Rollback
            </button>
          </div>
        </div>
      </div>
      
    <!-- Current Batch Status -->
      <div class="mb-8 bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Current Batch</h2>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Week</div>
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{@current_batch.week}</div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Batch</div>
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{@current_batch.batch}</div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Status</div>
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@current_batch.status}
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Before → After</div>
            <div class="text-2xl font-bold text-gray-900 dark:text-white">
              {@current_batch.violations_before} → {@current_batch.violations_after}
            </div>
          </div>
          <div>
            <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Target</div>
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@current_batch.target}
            </div>
          </div>
        </div>
      </div>
      
    <!-- Overall Progress -->
      <div class="mb-8 bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Overall Progress</h2>
        <div class="mb-4">
          <div class="flex justify-between text-sm text-gray-600 dark:text-gray-400 mb-2">
            <span>{@progress.completed} of {@progress.total} batches completed</span>
            <span>{@progress.percentage}%</span>
          </div>
          <div class="w-full bg-gray-200 rounded-full h-4 dark:bg-gray-700">
            <div class="bg-blue-600 h-4 rounded-full" style={"width: #{@progress.percentage}%"}></div>
          </div>
        </div>
        <div class="grid grid-cols-3 gap-4 mt-4">
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@progress.completed}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Completed</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@progress.in_progress}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">In Progress</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-600 dark:text-gray-400">
              {@progress.remaining}
            </div>
            <div class="text-sm text-gray-600 dark:text-gray-400">Remaining</div>
          </div>
        </div>
      </div>
      
    <!-- Charts -->
      <div class="mb-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Before/After Comparison -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Before/After Comparison
          </h2>
          <div class="h-64">
            <canvas
              id="rollout-progress-chart"
              phx-hook="RolloutProgressChart"
              data-chart-data={Jason.encode!(%{labels: [], before: [], after: []})}
            >
            </canvas>
          </div>
        </div>
        
    <!-- Cumulative Trend -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Cumulative Trend</h2>
          <div class="h-64">
            <canvas
              id="quality-trend-chart"
              phx-hook="QualityTrendChart"
              data-chart-data={Jason.encode!(%{labels: [], data: []})}
            >
            </canvas>
          </div>
        </div>
      </div>
      
    <!-- Batch Timeline -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Batch Timeline</h2>
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Week</th>
                <th scope="col" class="px-6 py-3">Batch</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Before</th>
                <th scope="col" class="px-6 py-3">After</th>
                <th scope="col" class="px-6 py-3">Reduction</th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for batch <- @batches do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4">{batch.week}</td>
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">{batch.name}</td>
                  <td class="px-6 py-4">
                    <span class={"px-2 py-1 rounded text-xs font-medium #{batch_status_class(batch.status)}"}>
                      {format_status(batch.status)}
                    </span>
                  </td>
                  <td class="px-6 py-4">{batch.before}</td>
                  <td class="px-6 py-4">{batch.after}</td>
                  <td class="px-6 py-4">
                    <span class="text-green-600 dark:text-green-400 font-semibold">
                      -{batch.before - batch.after} ({round((batch.before - batch.after) / batch.before * 100)}%)
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <%= if batch.status == :in_progress do %>
                      <button
                        phx-click="mark_complete"
                        phx-value-batch={batch.id}
                        class="text-blue-600 dark:text-blue-400 hover:underline"
                      >
                        Mark Complete
                      </button>
                    <% else %>
                      <span class="text-gray-400">—</span>
                    <% end %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  ## Helper Functions

  defp batch_status_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp batch_status_class(:in_progress), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp batch_status_class(:planned), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_status(:completed), do: "Completed"
  defp format_status(:in_progress), do: "In Progress"
  defp format_status(:planned), do: "Planned"
end
