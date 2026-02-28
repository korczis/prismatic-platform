defmodule PrismaticWeb.DevTools.Benchmarks.IndexLive do
  @moduledoc """
  Benchmarks viewer for the Prismatic Platform.

  Production-ready benchmark execution interface with:
  - Auto-discovery of benchmark files
  - Real-time benchmark execution with progress
  - Interactive performance visualizations
  - Historical trend analysis
  - Comparison between benchmark runs
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.BenchmarkRunner

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "benchmark_runner_status")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "benchmark_runner_results")
    end

    benchmark_files = BenchmarkRunner.list_benchmark_files()
    results = BenchmarkRunner.get_benchmark_results()
    status = BenchmarkRunner.get_benchmark_status()

    socket =
      socket
      |> assign(:page_title, "Benchmarks")
      |> assign(:benchmark_files, benchmark_files)
      |> assign(:results, results)
      |> assign(:status, status)
      |> assign(:selected_app, nil)
      # dashboard, results, trends
      |> assign(:view_mode, "dashboard")

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"app" => app_name}, _uri, socket) do
    app_results = BenchmarkRunner.get_app_results(app_name)

    socket =
      socket
      |> assign(:selected_app, app_name)
      |> assign(:app_results, app_results)
      |> assign(:page_title, "Benchmarks - #{app_name}")

    {:noreply, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :selected_app, nil)}
  end

  @impl true
  def handle_event("run_benchmarks", _params, socket) do
    BenchmarkRunner.run_benchmarks()
    socket = put_flash(socket, :info, "Starting benchmark execution...")
    {:noreply, socket}
  end

  @impl true
  def handle_event("run_app_benchmarks", %{"app" => app}, socket) do
    BenchmarkRunner.run_app_benchmarks(app)
    socket = put_flash(socket, :info, "Running benchmarks for #{app}...")
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_view", %{"view" => view}, socket) do
    {:noreply, assign(socket, :view_mode, view)}
  end

  @impl true
  def handle_info({:benchmark_status, data}, socket) do
    socket = assign(socket, :status, data)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:benchmark_results, data}, socket) do
    updated_results =
      [data.results | socket.assigns.results]
      |> List.flatten()
      |> Enum.take(100)

    socket = assign(socket, :results, updated_results)
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <.dev_breadcrumb items={breadcrumb_items(@selected_app)} />
      
    <!-- Header -->
      <div class="flex justify-between items-center mb-8">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            <%= if @selected_app do %>
              {@selected_app} Benchmarks
            <% else %>
              Performance Benchmarks
            <% end %>
          </h1>
          <p class="text-gray-400">
            Execute and analyze performance benchmarks with Benchee integration
          </p>
        </div>

        <div class="flex space-x-3">
          <%= unless @status.status == :running do %>
            <button
              type="button"
              phx-click="run_benchmarks"
              class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg flex items-center space-x-2"
            >
              <.icon name="hero-play" class="w-4 h-4" />
              <span>Run All Benchmarks</span>
            </button>
          <% end %>

          <%= if @selected_app do %>
            <.link navigate="/dev/benchmarks" class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg">
              ← Back to Dashboard
            </.link>
          <% end %>
        </div>
      </div>
      
    <!-- Execution Status -->
      <%= if @status.status == :running do %>
        <div class="mb-6 p-4 bg-gray-800 border border-gray-700 rounded-lg">
          <div class="flex items-center space-x-4">
            <div class="animate-spin">
              <.icon name="hero-arrow-path" class="w-5 h-5 text-indigo-400" />
            </div>
            <div class="flex-1">
              <p class="text-white font-medium">
                Running benchmarks
                <%= if @status.current_benchmark do %>
                  - {@status.current_benchmark}
                <% end %>
              </p>
              <%= if @status.progress > 0 do %>
                <div class="mt-2 bg-gray-700 rounded-full h-2">
                  <div
                    class="bg-indigo-600 h-2 rounded-full transition-all duration-300"
                    style={"width: #{@status.progress}%"}
                  >
                  </div>
                </div>
                <p class="text-sm text-gray-400 mt-1">
                  {Float.round(@status.progress, 1)}% complete
                </p>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- View Toggle -->
      <div class="mb-6">
        <div class="flex space-x-1 bg-gray-800 rounded-lg p-1 w-fit">
          <button
            type="button"
            phx-click="change_view"
            phx-value-view="dashboard"
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium",
              if(@view_mode == "dashboard", do: "bg-indigo-600 text-white", else: "text-gray-400 hover:text-white")
            ]}
          >
            Dashboard
          </button>
          <button
            type="button"
            phx-click="change_view"
            phx-value-view="results"
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium",
              if(@view_mode == "results", do: "bg-indigo-600 text-white", else: "text-gray-400 hover:text-white")
            ]}
          >
            Results
          </button>
          <button
            type="button"
            phx-click="change_view"
            phx-value-view="trends"
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium",
              if(@view_mode == "trends", do: "bg-indigo-600 text-white", else: "text-gray-400 hover:text-white")
            ]}
          >
            Trends
          </button>
        </div>
      </div>
      
    <!-- Content -->
      <%= case @view_mode do %>
        <% "dashboard" -> %>
          <%= if @selected_app do %>
            <.render_app_benchmarks app={@selected_app} results={@app_results} />
          <% else %>
            <.render_benchmark_dashboard files={@benchmark_files} results={@results} />
          <% end %>
        <% "results" -> %>
          <.render_benchmark_results results={@results} />
        <% "trends" -> %>
          <.render_performance_trends results={@results} />
      <% end %>
    </div>
    """
  end

  # Private render functions

  defp render_benchmark_dashboard(assigns) do
    ~H"""
    <!-- Summary Stats -->
    <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
      <.dev_stat_card
        icon="hero-document-text"
        label="Benchmark Files"
        value={length(@files)}
      />
      <.dev_stat_card
        icon="hero-chart-bar"
        label="Recent Results"
        value={length(@results)}
      />
      <.dev_stat_card
        icon="hero-clock"
        label="Avg IPS"
        value={avg_ips(@results)}
      />
    </div>

    <!-- Apps with Benchmarks -->
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for {app, app_files} <- Enum.group_by(@files, & &1.app) do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex items-center space-x-4 mb-4">
            <div class="p-2 bg-indigo-600 rounded-lg">
              <.icon name="hero-chart-bar" class="w-6 h-6 text-white" />
            </div>
            <div>
              <h3 class="font-semibold text-white">{app}</h3>
              <p class="text-sm text-gray-400">
                {length(app_files)} benchmark files
              </p>
            </div>
          </div>

          <div class="space-y-2 mb-4">
            <%= for file <- Enum.take(app_files, 3) do %>
              <div class="text-sm text-gray-300">
                <.icon name="hero-document" class="w-3 h-3 inline mr-1" />
                {file.file}
              </div>
            <% end %>
            <%= if length(app_files) > 3 do %>
              <div class="text-sm text-gray-400">
                +{length(app_files) - 3} more files
              </div>
            <% end %>
          </div>

          <div class="flex space-x-2">
            <.link
              navigate={"/dev/benchmarks/#{app}"}
              class="flex-1 px-3 py-2 bg-indigo-600 hover:bg-indigo-700 text-white text-center rounded-lg text-sm"
            >
              View Results
            </.link>
            <button
              type="button"
              phx-click="run_app_benchmarks"
              phx-value-app={app}
              class="px-3 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm"
            >
              <.icon name="hero-play" class="w-4 h-4" />
            </button>
          </div>
        </div>
      <% end %>
    </div>

    <%= if length(@files) == 0 do %>
      <div class="text-center py-16">
        <.icon name="hero-chart-bar" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
        <h3 class="text-lg font-medium text-white mb-2">No benchmark files found</h3>
        <p class="text-gray-400 mb-4">
          Create benchmark files in <code class="bg-gray-800 px-2 py-1 rounded">apps/*/bench/*.exs</code>
        </p>
        <p class="text-sm text-gray-500">
          Use Benchee to create performance benchmarks for your code
        </p>
      </div>
    <% end %>
    """
  end

  defp render_benchmark_results(assigns) do
    ~H"""
    <div class="bg-gray-800 border border-gray-700 rounded-lg overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-700">
        <h3 class="text-lg font-medium text-white">Benchmark Results</h3>
      </div>
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-gray-700">
            <tr>
              <th class="px-4 py-3 text-left font-medium text-white">Benchmark</th>
              <th class="px-4 py-3 text-left font-medium text-white">App</th>
              <th class="px-4 py-3 text-right font-medium text-white">IPS</th>
              <th class="px-4 py-3 text-right font-medium text-white">Average</th>
              <th class="px-4 py-3 text-left font-medium text-white">Timestamp</th>
            </tr>
          </thead>
          <tbody>
            <%= for result <- Enum.take(@results, 50) do %>
              <tr class="border-t border-gray-700">
                <td class="px-4 py-3 font-medium text-white">{result.name}</td>
                <td class="px-4 py-3 text-gray-300">{result.app}</td>
                <td class="px-4 py-3 text-right text-green-400 font-mono">
                  {Float.round(result.ips, 2)}
                </td>
                <td class="px-4 py-3 text-right text-gray-300 font-mono">
                  {format_time(result.average)}
                </td>
                <td class="px-4 py-3 text-gray-400">
                  {Calendar.strftime(result.timestamp, "%m/%d %H:%M:%S")}
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>

    <%= if length(@results) == 0 do %>
      <div class="text-center py-16">
        <.icon name="hero-chart-bar-square" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
        <h3 class="text-lg font-medium text-white mb-2">No benchmark results</h3>
        <p class="text-gray-400">Run some benchmarks to see results here</p>
      </div>
    <% end %>
    """
  end

  defp render_performance_trends(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Performance Trends</h3>
        <div id="trends-chart" phx-hook="TrendsChart" class="h-64">
          <!-- Chart.js chart will be rendered here -->
        </div>
      </div>
      
    <!-- Top Performers -->
      <%= if length(@results) > 0 do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <h3 class="text-lg font-medium text-white mb-4">Top Performers</h3>
          <div class="space-y-3">
            <%= for {result, index} <- @results |> Enum.sort_by(& &1.ips, :desc) |> Enum.take(5) |> Enum.with_index(1) do %>
              <div class="flex items-center space-x-4">
                <div class="flex-shrink-0 w-8 h-8 bg-indigo-600 rounded-full flex items-center justify-center text-white font-bold text-sm">
                  {index}
                </div>
                <div class="flex-1">
                  <p class="font-medium text-white">{result.name}</p>
                  <p class="text-sm text-gray-400">{result.app}</p>
                </div>
                <div class="text-right">
                  <p class="font-mono text-green-400">{Float.round(result.ips, 2)} ips</p>
                  <p class="text-sm text-gray-400">{format_time(result.average)}</p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_app_benchmarks(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= for result <- @results do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex justify-between items-start mb-4">
            <div>
              <h3 class="text-lg font-medium text-white">{result.name}</h3>
              <p class="text-sm text-gray-400">
                Last run: {Calendar.strftime(result.timestamp, "%B %d, %Y at %H:%M:%S")}
              </p>
            </div>
            <div class="text-right">
              <div class="text-2xl font-bold text-green-400">{Float.round(result.ips, 2)}</div>
              <div class="text-sm text-gray-400">iterations/sec</div>
            </div>
          </div>

          <div class="grid grid-cols-2 md:grid-cols-3 gap-4">
            <div class="text-center">
              <div class="font-mono text-white">{format_time(result.average)}</div>
              <div class="text-sm text-gray-400">Average</div>
            </div>
            <div class="text-center">
              <div class="font-mono text-white">{format_time(result.median)}</div>
              <div class="text-sm text-gray-400">Median</div>
            </div>
            <%= if result.memory_usage do %>
              <div class="text-center">
                <div class="font-mono text-white">{format_memory(result.memory_usage)}</div>
                <div class="text-sm text-gray-400">Memory</div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>

      <%= if length(@results) == 0 do %>
        <div class="text-center py-16">
          <.icon name="hero-chart-bar" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
          <h3 class="text-lg font-medium text-white mb-2">No benchmark results</h3>
          <p class="text-gray-400 mb-4">No results found for {@app}</p>
          <button
            type="button"
            phx-click="run_app_benchmarks"
            phx-value-app={@app}
            class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg"
          >
            Run Benchmarks
          </button>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions

  defp breadcrumb_items(nil) do
    [{"Dev Tools", "/dev"}, {"Benchmarks", "/dev/benchmarks"}]
  end

  defp breadcrumb_items(app_name) do
    [
      {"Dev Tools", "/dev"},
      {"Benchmarks", "/dev/benchmarks"},
      {app_name, "/dev/benchmarks/#{app_name}"}
    ]
  end

  defp avg_ips([]), do: "0"

  defp avg_ips(results) do
    avg = results |> Enum.map(& &1.ips) |> Enum.sum() |> Kernel./(length(results))
    avg |> Float.round(1) |> to_string()
  end

  defp format_time(microseconds) when is_number(microseconds) do
    cond do
      microseconds >= 1_000_000 -> "#{Float.round(microseconds / 1_000_000, 2)}s"
      microseconds >= 1_000 -> "#{Float.round(microseconds / 1_000, 2)}ms"
      true -> "#{Float.round(microseconds, 2)}μs"
    end
  end

  defp format_time(_), do: "N/A"

  defp format_memory(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)}GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)}MB"
      bytes >= 1_024 -> "#{Float.round(bytes / 1_024, 2)}KB"
      true -> "#{bytes}B"
    end
  end

  defp format_memory(_), do: "N/A"
end
