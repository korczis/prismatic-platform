defmodule PrismaticWeb.DevTools.DashboardLive do
  @moduledoc """
  Developer Tools hub — unified dashboard with summary stats, quick navigation,
  and cross-tool overview.

  Route: /dev/tools
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.DocBrowser
  alias PrismaticWeb.DevTools.PerformanceCache

  @impl true
  def mount(_params, _session, socket) do
    # Use performance cache for sub-100ms loading
    case PerformanceCache.get_dashboard_data() do
      {:ok, cached_data} ->
        socket =
          socket
          |> assign(:page_title, "Developer Tools")
          |> assign(:tools, cached_data.tools)
          |> assign(:doc_stats, cached_data.doc_stats)

        {:ok, socket}

      {:error, _reason} ->
        # Fallback to parallel data loading
        start_time = System.monotonic_time(:millisecond)

        # Execute data loading operations in parallel
        doc_stats_task = Task.async(fn -> fetch_doc_stats() end)
        tools_task = Task.async(fn -> fetch_tools_with_summaries() end)

        # Await results with timeout
        doc_stats = Task.await(doc_stats_task, 5_000)
        tools_with_summaries = Task.await(tools_task, 5_000)

        duration = System.monotonic_time(:millisecond) - start_time

        # Emit telemetry for performance monitoring
        :telemetry.execute(
          [:prismatic_web, :dashboard, :mount],
          %{duration_ms: duration},
          %{cache_miss: true}
        )

        socket =
          socket
          |> assign(:page_title, "Developer Tools")
          |> assign(:tools, tools_with_summaries)
          |> assign(:doc_stats, doc_stats)

        {:ok, socket}
    end
  rescue
    error ->
      # Ultimate fallback with empty data
      :telemetry.execute(
        [:prismatic_web, :dashboard, :mount_error],
        %{count: 1},
        %{error: inspect(error)}
      )

      socket =
        socket
        |> assign(:page_title, "Developer Tools")
        |> assign(:tools, [])
        |> assign(:doc_stats, %{
          total_modules: 0,
          documented_modules: 0,
          total_functions: 0,
          specs_count: 0,
          total_apps: 0,
          spec_coverage: 0.0
        })

      {:ok, socket}
  end

  @impl true
  def handle_event("refresh_cache", _params, socket) do
    # Force cache refresh
    PerformanceCache.force_refresh()

    # Show feedback to user
    socket = put_flash(socket, :info, "Dashboard cache refreshed successfully")

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <div class="mb-8 flex justify-between items-center">
        <div>
          <h1 class="text-3xl font-bold text-white">Developer Tools</h1>
          <p class="mt-2 text-gray-400">Build, test, and analyze the platform</p>
        </div>
        <button
          phx-click="refresh_cache"
          class="inline-flex items-center gap-2 px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium rounded-lg transition-colors"
        >
          <.icon name="hero-arrow-path" class="w-4 h-4" /> Refresh
        </button>
      </div>
      
    <!-- Summary Stats Row -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
        <.dev_stat_card
          label="Modules"
          value={to_string(@doc_stats.total_modules)}
          icon="hero-cube"
          color="indigo"
        />
        <.dev_stat_card
          label="Spec Coverage"
          value={"#{@doc_stats.spec_coverage}%"}
          icon="hero-clipboard-document-list"
          color={spec_coverage_color(@doc_stats.spec_coverage)}
        />
        <.dev_stat_card
          label="Functions"
          value={to_string(@doc_stats.total_functions)}
          icon="hero-code-bracket"
          color="blue"
        />
        <.dev_stat_card
          label="Apps"
          value={to_string(@doc_stats.total_apps)}
          icon="hero-squares-2x2"
          color="green"
        />
      </div>
      
    <!-- Quick Navigation -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-3 mb-8">
        <.link
          navigate={~p"/dev/docs"}
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-indigo-500/50 transition-colors"
        >
          <.icon name="hero-book-open" class="w-5 h-5 text-indigo-400" />
          <span class="text-sm font-medium text-white">Documentation</span>
        </.link>
        <.link
          navigate={~p"/dev/coverage"}
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-green-500/50 transition-colors"
        >
          <.icon name="hero-shield-check" class="w-5 h-5 text-green-400" />
          <span class="text-sm font-medium text-white">Coverage</span>
        </.link>
        <.link
          navigate={~p"/dev/tests"}
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-blue-500/50 transition-colors"
        >
          <.icon name="hero-beaker" class="w-5 h-5 text-blue-400" />
          <span class="text-sm font-medium text-white">Tests</span>
        </.link>
        <.link
          navigate={~p"/dev/benchmarks"}
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-amber-500/50 transition-colors"
        >
          <.icon name="hero-bolt" class="w-5 h-5 text-amber-400" />
          <span class="text-sm font-medium text-white">Benchmarks</span>
        </.link>
      </div>

      <div :if={@tools == []} class="text-center py-12 text-gray-500">
        No developer tools registered yet.
      </div>
      
    <!-- Tool Cards -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
        <div
          :for={tool <- @tools}
          class="bg-gray-800 rounded-lg border border-gray-700 p-6 hover:border-indigo-500/50 transition-colors"
        >
          <div class="flex items-center gap-3 mb-3">
            <div class="p-2 bg-indigo-500/10 rounded-lg">
              <.icon name={tool.icon} class="w-6 h-6 text-indigo-400" />
            </div>
            <h3 class="text-lg font-semibold text-white">{tool.title}</h3>
          </div>
          <p class="text-gray-400 text-sm mb-4">{tool.description}</p>

          <%!-- Coverage-specific summary --%>
          <div :if={tool.slug == "coverage" and map_size(tool.summary) > 0} class="mb-4 space-y-2">
            <.coverage_bar percentage={tool.summary[:percentage] || 0.0} />
            <div class="flex justify-between text-xs text-gray-500">
              <span>{tool.summary[:total_apps] || 0} apps</span>
              <span>{tool.summary[:total_covered] || 0}/{tool.summary[:total_lines] || 0} lines</span>
            </div>
          </div>

          <.link
            :if={Map.has_key?(tool, :route)}
            navigate={tool.route}
            class="inline-flex items-center text-sm font-medium text-indigo-400 hover:text-indigo-300"
          >
            Open <.icon name="hero-arrow-right-mini" class="w-4 h-4 ml-1" />
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp fetch_doc_stats do
    case PerformanceCache.get_doc_stats() do
      {:ok, stats} ->
        stats

      {:error, _reason} ->
        # Direct fallback to DocBrowser with timeout protection
        try do
          task =
            Task.async(fn ->
              stats = DocBrowser.get_stats()

              spec_coverage =
                if stats.total_functions > 0 do
                  Float.round(stats.specs_count / stats.total_functions * 100.0, 1)
                else
                  0.0
                end

              Map.put(stats, :spec_coverage, spec_coverage)
            end)

          Task.await(task, 3_000)
        rescue
          _ ->
            %{
              total_modules: 0,
              documented_modules: 0,
              total_functions: 0,
              specs_count: 0,
              total_apps: 0,
              spec_coverage: 0.0
            }
        end
    end
  end

  defp fetch_tools_with_summaries do
    case PerformanceCache.get_tools_with_summaries() do
      {:ok, tools} ->
        tools

      {:error, _reason} ->
        # Direct fallback with parallel processing
        try do
          tools = PrismaticWeb.DevTools.Registry.list_tools()

          # Use Task.async_stream for parallel tool summary fetching
          tools
          |> Task.async_stream(
            fn tool ->
              summary =
                case tool.module.get_summary() do
                  {:ok, s} -> s
                  _ -> %{}
                end

              Map.put(tool, :summary, summary)
            end,
            max_concurrency: System.schedulers_online() * 2,
            timeout: 2_000,
            on_timeout: :kill_task
          )
          |> Enum.map(fn
            {:ok, result} -> result
            {:exit, :timeout} -> %{title: "Unknown", slug: "timeout", summary: %{}}
          end)
          |> Enum.reject(&(&1.slug == "timeout"))
        rescue
          _ ->
            []
        end
    end
  end

  defp spec_coverage_color(pct) when pct >= 80, do: "green"
  defp spec_coverage_color(pct) when pct >= 60, do: "yellow"
  defp spec_coverage_color(pct) when pct >= 40, do: "yellow"
  defp spec_coverage_color(_pct), do: "red"
end
