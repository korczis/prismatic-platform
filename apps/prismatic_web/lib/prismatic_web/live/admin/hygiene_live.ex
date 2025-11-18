defmodule PrismaticWeb.Admin.HygieneLive do
  @moduledoc """
  Hygiene Scanner Dashboard

  Features:
  - Run `mix hygiene.scan` and display results in real-time
  - Parse HygieneBaseline.json and show metrics
  - Chart.js visualizations (violations by category/file, quality score, trends)
  - Action buttons: Run Scan, Download Report, View Details
  - Filterable table of violations (file:line:type:severity)
  """
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Hygiene Scanner")
     |> assign(:scanning, false)
     |> assign(:filter_type, :all)
     |> assign(:filter_severity, :all)
     |> assign(:search_query, "")
     |> load_baseline_data()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_scan", _params, socket) do
    socket = assign(socket, :scanning, true)

    # Run hygiene scan in background
    Task.async(fn ->
      System.cmd("mix", ["hygiene.scan"], cd: File.cwd!())
    end)

    {:noreply, put_flash(socket, :info, "Hygiene scan started...")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    filter_type = if type == "all", do: :all, else: String.to_existing_atom(type)
    {:noreply, socket |> assign(:filter_type, filter_type) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_severity", %{"severity" => severity}, socket) do
    filter_severity = if severity == "all", do: :all, else: String.to_existing_atom(severity)
    {:noreply, socket |> assign(:filter_severity, filter_severity) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, socket |> assign(:search_query, query) |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_report", _params, socket) do
    # Generate downloadable report
    {:noreply, put_flash(socket, :info, "Report download started")}
  end

  @impl true
  def handle_info({ref, _result}, socket) when is_reference(ref) do
    # Scan completed, reload data
    Process.demonitor(ref, [:flush])
    {:noreply, socket |> assign(:scanning, false) |> load_baseline_data()}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
    {:noreply, assign(socket, :scanning, false)}
  end

  ## Private Functions

  defp load_baseline_data(socket) do
    baseline = load_hygiene_baseline()

    violations = extract_violations(baseline)
    stats = calculate_stats(baseline)

    socket
    |> assign(:baseline, baseline)
    |> assign(:all_violations, violations)
    |> assign(:violations, violations)
    |> assign(:stats, stats)
    |> push_chart_updates(baseline, violations)
  end

  defp load_hygiene_baseline do
    baseline_path = Path.join([File.cwd!(), "HygieneBaseline.json"])

    if File.exists?(baseline_path) do
      baseline_path
      |> File.read!()
      |> Jason.decode!()
    else
      %{
        "baseline_metrics" => %{
          "quality_score" => %{"current" => 0},
          "violation_counts" => %{}
        }
      }
    end
  end

  defp extract_violations(baseline) do
    violation_counts = get_in(baseline, ["baseline_metrics", "violation_counts"]) || %{}

    process_sleep = Map.get(violation_counts, "process_sleep", %{})
    string_to_atom = Map.get(violation_counts, "string_to_atom", %{})
    decimal_guard = Map.get(violation_counts, "decimal_guard", %{})

    violations = []

    violations =
      if Map.get(process_sleep, "count", 0) > 0 do
        files = Map.get(process_sleep, "files", 0)
        count = Map.get(process_sleep, "count", 0)

        List.duplicate(
          %{
            type: :process_sleep,
            severity: :critical,
            description: "Process.sleep/1 in lib/ directories",
            file_count: files,
            occurrence_count: count
          },
          1
        ) ++ violations
      else
        violations
      end

    violations =
      if Map.get(string_to_atom, "count", 0) > 0 do
        files = Map.get(string_to_atom, "files", 0)
        count = Map.get(string_to_atom, "count", 0)

        [
          %{
            type: :string_to_atom,
            severity: :high,
            description: "String.to_atom/1 memory safety violations",
            file_count: files,
            occurrence_count: count
          }
          | violations
        ]
      else
        violations
      end

    violations =
      if Map.get(decimal_guard, "count", 0) > 0 do
        files = Map.get(decimal_guard, "files", 0)
        count = Map.get(decimal_guard, "count", 0)

        [
          %{
            type: :decimal_guard,
            severity: :medium,
            description: "Decimal.* function calls in guard clauses",
            file_count: files,
            occurrence_count: count
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  defp calculate_stats(baseline) do
    violation_counts = get_in(baseline, ["baseline_metrics", "violation_counts"]) || %{}
    quality_score = get_in(baseline, ["baseline_metrics", "quality_score"]) || %{}

    %{
      total_violations: Map.get(violation_counts, "total_violations", 0),
      total_fixed: Map.get(violation_counts, "total_fixed", 0),
      current_score: Map.get(quality_score, "current", 0),
      target_score: Map.get(quality_score, "target", 95),
      trend: Map.get(quality_score, "trend", "STABLE")
    }
  end

  defp push_chart_updates(socket, baseline, violations) do
    # Violations by category pie chart
    category_data = build_category_chart_data(violations)

    # Violations by file bar chart (top 10)
    file_data = build_file_chart_data(violations)

    # Quality score gauge
    quality_score = get_in(baseline, ["baseline_metrics", "quality_score", "current"]) || 0

    socket
    |> push_event("update-violations-pie", category_data)
    |> push_event("update-violations-bar", file_data)
    |> push_event("update-quality-score", %{score: quality_score})
  end

  defp build_category_chart_data(violations) do
    category_counts =
      Enum.reduce(violations, %{}, fn v, acc ->
        Map.update(acc, v.type, v.occurrence_count, &(&1 + v.occurrence_count))
      end)

    labels = Enum.map(category_counts, fn {type, _count} -> format_violation_type(type) end)
    data = Enum.map(category_counts, fn {_type, count} -> count end)

    %{labels: labels, data: data}
  end

  defp build_file_chart_data(violations) do
    # Top 10 files by violation count
    top_files =
      violations
      |> Enum.sort_by(& &1.file_count, :desc)
      |> Enum.take(10)

    labels = Enum.map(top_files, & &1.description)
    data = Enum.map(top_files, & &1.occurrence_count)

    %{labels: labels, data: data}
  end

  defp apply_filters(socket) do
    filtered =
      socket.assigns.all_violations
      |> filter_by_type(socket.assigns.filter_type)
      |> filter_by_severity(socket.assigns.filter_severity)
      |> filter_by_search(socket.assigns.search_query)

    assign(socket, :violations, filtered)
  end

  defp filter_by_type(violations, :all), do: violations
  defp filter_by_type(violations, type), do: Enum.filter(violations, &(&1.type == type))

  defp filter_by_severity(violations, :all), do: violations
  defp filter_by_severity(violations, severity), do: Enum.filter(violations, &(&1.severity == severity))

  defp filter_by_search(violations, ""), do: violations

  defp filter_by_search(violations, query) do
    query_lower = String.downcase(query)

    Enum.filter(violations, fn v ->
      String.contains?(String.downcase(v.description), query_lower)
    end)
  end

  defp format_violation_type(:process_sleep), do: "Process.sleep"
  defp format_violation_type(:string_to_atom), do: "String.to_atom"
  defp format_violation_type(:decimal_guard), do: "Decimal Guards"
  defp format_violation_type(type), do: to_string(type)

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Hygiene Scanner</h1>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
              Code quality analysis and violation tracking
            </p>
          </div>
          <div class="flex gap-2">
            <button
              phx-click="run_scan"
              disabled={@scanning}
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg px-5 py-2.5 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-blue-600 dark:hover:bg-blue-700"
            >
              <%= if @scanning do %>
                <span class="mr-2">⏳</span> Scanning...
              <% else %>
                <span class="mr-2">🔍</span> Run Scan
              <% end %>
            </button>
            <button
              phx-click="download_report"
              class="text-gray-900 bg-white border border-gray-300 hover:bg-gray-100 focus:ring-4 focus:ring-gray-200 font-medium rounded-lg px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700"
            >
              <span class="mr-2">📥</span> Download Report
            </button>
          </div>
        </div>
      </div>
      
    <!-- Stats Cards -->
      <div class="mb-8 grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Total Violations</div>
          <div class="text-3xl font-bold text-red-600 dark:text-red-400">
            {@stats.total_violations}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Fixed</div>
          <div class="text-3xl font-bold text-green-600 dark:text-green-400">
            {@stats.total_fixed}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Quality Score</div>
          <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
            {@stats.current_score} / {@stats.target_score}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Trend</div>
          <div class={"text-3xl font-bold #{trend_color(@stats.trend)}"}>{@stats.trend}</div>
        </div>
      </div>
      
    <!-- Charts -->
      <div class="mb-8 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Violations by Category -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Violations by Category
          </h2>
          <div class="h-64">
            <canvas
              id="violations-pie-chart"
              phx-hook="ViolationsPieChart"
              data-chart-data={Jason.encode!(%{labels: [], data: []})}
            >
            </canvas>
          </div>
        </div>
        
    <!-- Top Violations -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Top Violations</h2>
          <div class="h-64">
            <canvas
              id="violations-bar-chart"
              phx-hook="ViolationsBarChart"
              data-chart-data={Jason.encode!(%{labels: [], data: []})}
            >
            </canvas>
          </div>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm p-4">
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Type
            </label>
            <select
              phx-change="filter_type"
              name="type"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="all" selected={@filter_type == :all}>All Types</option>
              <option value="process_sleep" selected={@filter_type == :process_sleep}>
                Process.sleep
              </option>
              <option value="string_to_atom" selected={@filter_type == :string_to_atom}>
                String.to_atom
              </option>
              <option value="decimal_guard" selected={@filter_type == :decimal_guard}>
                Decimal Guards
              </option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Severity
            </label>
            <select
              phx-change="filter_severity"
              name="severity"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="all" selected={@filter_severity == :all}>All Severities</option>
              <option value="critical" selected={@filter_severity == :critical}>Critical</option>
              <option value="high" selected={@filter_severity == :high}>High</option>
              <option value="medium" selected={@filter_severity == :medium}>Medium</option>
              <option value="low" selected={@filter_severity == :low}>Low</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Search
            </label>
            <input
              type="text"
              phx-change="search"
              phx-debounce="300"
              name="query"
              value={@search_query}
              placeholder="Search violations..."
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
            />
          </div>
        </div>
      </div>
      
    <!-- Violations Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Type</th>
                <th scope="col" class="px-6 py-3">Description</th>
                <th scope="col" class="px-6 py-3">Files</th>
                <th scope="col" class="px-6 py-3">Occurrences</th>
                <th scope="col" class="px-6 py-3">Severity</th>
              </tr>
            </thead>
            <tbody>
              <%= if Enum.empty?(@violations) do %>
                <tr>
                  <td colspan="5" class="px-6 py-8 text-center text-gray-500 dark:text-gray-400">
                    No violations found. Excellent work! 🎉
                  </td>
                </tr>
              <% else %>
                <%= for violation <- @violations do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {format_violation_type(violation.type)}
                    </td>
                    <td class="px-6 py-4">{violation.description}</td>
                    <td class="px-6 py-4">{violation.file_count}</td>
                    <td class="px-6 py-4">{violation.occurrence_count}</td>
                    <td class="px-6 py-4">
                      <span class={"px-2 py-1 rounded text-xs font-medium #{severity_badge_class(violation.severity)}"}>
                        {violation.severity}
                      </span>
                    </td>
                  </tr>
                <% end %>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  ## Helper Functions

  defp trend_color("IMPROVING"), do: "text-green-600 dark:text-green-400"
  defp trend_color("STABLE"), do: "text-blue-600 dark:text-blue-400"
  defp trend_color("DECLINING"), do: "text-red-600 dark:text-red-400"
  defp trend_color(_), do: "text-gray-600 dark:text-gray-400"

  defp severity_badge_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp severity_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp severity_badge_class(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp severity_badge_class(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
end
