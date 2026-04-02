# TACH:PROPERTY_OK - LiveView module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Phoenix LiveView callbacks (mount/render/handle_*) are self-documenting
# DOCS:NO_SPEC_OK - LiveView callbacks have implicit specs from Phoenix framework
# OTEL:OK - Telemetry events emitted on page load
# KNOW:INTERNAL - Quality infrastructure UI
defmodule PrismaticWeb.Hub.QualityReportsLive do
  @moduledoc """
  Production-ready Quality Reports dashboard displaying test results,
  Benchee benchmark reports, and coverage data in a unified interface.

  ## Features

  - Real-time test results per app (passed/failed/skipped/duration)
  - Benchee benchmark reports (IPS, average, median, memory)
  - Coverage percentage per app with visual bars
  - Overview summary cards with aggregate metrics
  - PubSub-driven real-time updates
  - Disk-persisted data survives restarts

  ## Routes

  - `/hub/quality/reports` - Main dashboard

  ## PubSub Subscriptions

  - `"quality_reports:tests"` - Test result updates
  - `"quality_reports:benchmarks"` - Benchmark result updates
  - `"quality_reports:coverage"` - Coverage data updates
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.QualityReports.Store

  @tabs ~w(overview tests benchmarks coverage)

  @impl true
  @spec mount(term(), term(), term()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    Store.ensure_started()

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:tests")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:benchmarks")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:coverage")

      :timer.send_interval(30_000, self(), :refresh)
    end

    overview = Store.get_overview()

    :telemetry.execute(
      [:prismatic, :quality_reports, :dashboard, :mounted],
      %{system_time: System.system_time()},
      %{}
    )

    socket =
      socket
      |> assign(:page_title, "Quality Reports")
      |> assign(:active_tab, "overview")
      |> assign(:tests, overview.tests)
      |> assign(:benchmarks, overview.benchmarks)
      |> assign(:coverage, overview.coverage)
      |> assign(:generated_at, overview.generated_at)
      |> assign(:sort_field, :app)
      |> assign(:sort_dir, :asc)
      |> assign(:search_query, "")

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_params(params, _uri, socket) do
    tab = Map.get(params, "tab", "overview")
    tab = if tab in @tabs, do: tab, else: "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in @tabs do
    {:noreply,
     socket
     |> assign(:active_tab, tab)
     |> push_patch(to: ~p"/hub/quality/reports?tab=#{tab}")}
  end

  def handle_event("switch_tab", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("sort", %{"field" => field}, socket) do
    current_field = socket.assigns.sort_field
    field_atom = String.to_existing_atom(field)

    new_dir =
      if current_field == field_atom do
        if socket.assigns.sort_dir == :asc, do: :desc, else: :asc
      else
        :asc
      end

    {:noreply, socket |> assign(:sort_field, field_atom) |> assign(:sort_dir, new_dir)}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, assign(socket, :search_query, String.trim(query))}
  end

  @impl true
  def handle_event("import_coverage", _params, socket) do
    paths = [
      "cover/excoveralls.json",
      "_build/test/cover/excoveralls.json",
      "coveralls.json"
    ]

    result =
      Enum.find_value(paths, {:error, :not_found}, fn path ->
        if File.exists?(path) do
          Store.import_from_json(path)
        end
      end)

    socket =
      case result do
        :ok ->
          coverage = Store.get_coverage_summary()
          socket |> assign(:coverage, coverage) |> put_flash(:info, "Coverage data imported")

        {:error, _reason} ->
          put_flash(socket, :error, "No coverage JSON found. Run: mix coveralls.json first.")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:test_results_updated, _app, _results}, socket) do
    tests = Store.get_test_summary()
    {:noreply, assign(socket, :tests, tests)}
  end

  def handle_info({:benchmark_results_updated, _name, _results}, socket) do
    benchmarks = Store.get_benchmark_summary()
    {:noreply, assign(socket, :benchmarks, benchmarks)}
  end

  def handle_info({:coverage_updated, _app, _coverage}, socket) do
    coverage = Store.get_coverage_summary()
    {:noreply, assign(socket, :coverage, coverage)}
  end

  def handle_info(:refresh, socket) do
    overview = Store.get_overview()

    socket =
      socket
      |> assign(:tests, overview.tests)
      |> assign(:benchmarks, overview.benchmarks)
      |> assign(:coverage, overview.coverage)
      |> assign(:generated_at, overview.generated_at)

    {:noreply, socket}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # -------------------------------------------------------------------
  # Render
  # -------------------------------------------------------------------

  @impl true
  @doc false
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Header --%>
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-white">Quality Reports</h1>
        <p class="text-gray-400 mt-1">
          Test results, benchmark reports, and coverage data — production-ready dashboard
        </p>
        <p :if={@generated_at} class="text-xs text-gray-500 mt-1">
          Last updated: {Calendar.strftime(@generated_at, "%Y-%m-%d %H:%M:%S UTC")}
        </p>
      </div>

      <%!-- Tab Navigation --%>
      <div class="mb-6 border-b border-white/10">
        <nav class="flex space-x-1" aria-label="Tabs">
          <button
            :for={tab <- ~w(overview tests benchmarks coverage)}
            phx-click="switch_tab"
            phx-value-tab={tab}
            class={[
              "px-4 py-2.5 text-sm font-medium rounded-t-lg transition-colors",
              if(@active_tab == tab,
                do: "bg-white/[0.06] text-white border-b-2 border-blue-500",
                else: "text-gray-400 hover:text-white hover:bg-white/[0.03]"
              )
            ]}
          >
            {tab_label(tab)}
          </button>
        </nav>
      </div>

      <%!-- Tab Content --%>
      <div>
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab tests={@tests} benchmarks={@benchmarks} coverage={@coverage} />
          <% "tests" -> %>
            <.tests_tab
              tests={@tests}
              sort_field={@sort_field}
              sort_dir={@sort_dir}
              search_query={@search_query}
            />
          <% "benchmarks" -> %>
            <.benchmarks_tab benchmarks={@benchmarks} sort_field={@sort_field} sort_dir={@sort_dir} />
          <% "coverage" -> %>
            <.coverage_tab coverage={@coverage} sort_field={@sort_field} sort_dir={@sort_dir} />
          <% _ -> %>
            <.overview_tab tests={@tests} benchmarks={@benchmarks} coverage={@coverage} />
        <% end %>
      </div>
    </div>
    """
  end

  # -------------------------------------------------------------------
  # Overview Tab
  # -------------------------------------------------------------------

  defp overview_tab(assigns) do
    ~H"""
    <%!-- Summary Cards --%>
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
      <%!-- Total Tests --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Total Tests</p>
            <p class="text-2xl font-bold text-white mt-1">{@tests.totals.total}</p>
          </div>
          <div class="p-2.5 bg-blue-500/10 rounded-lg">
            <.icon name="hero-beaker" class="w-6 h-6 text-blue-400" />
          </div>
        </div>
        <div class="mt-3 flex items-center space-x-3 text-xs">
          <span class="text-green-400">{@tests.totals.passed} passed</span>
          <span :if={@tests.totals.failed > 0} class="text-red-400">{@tests.totals.failed} failed</span>
          <span :if={@tests.totals.skipped > 0} class="text-yellow-400">{@tests.totals.skipped} skipped</span>
        </div>
      </div>

      <%!-- Pass Rate --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Pass Rate</p>
            <p class="text-2xl font-bold text-white mt-1">{pass_rate(@tests.totals)}%</p>
          </div>
          <div class={[
            "p-2.5 rounded-lg",
            if(pass_rate_float(@tests.totals) >= 95, do: "bg-green-500/10", else: "bg-yellow-500/10")
          ]}>
            <.icon
              name={if(pass_rate_float(@tests.totals) >= 95, do: "hero-check-circle", else: "hero-exclamation-triangle")}
              class={"w-6 h-6 #{if(pass_rate_float(@tests.totals) >= 95, do: "text-green-400", else: "text-yellow-400")}"}
            />
          </div>
        </div>
        <div class="mt-3">
          <div class="w-full bg-gray-700 rounded-full h-1.5">
            <div
              class={[
                "h-1.5 rounded-full",
                pass_rate_color(@tests.totals)
              ]}
              style={"width: #{pass_rate(@tests.totals)}%"}
            >
            </div>
          </div>
        </div>
      </div>

      <%!-- Benchmarks --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Benchmarks</p>
            <p class="text-2xl font-bold text-white mt-1">{length(@benchmarks)}</p>
          </div>
          <div class="p-2.5 bg-purple-500/10 rounded-lg">
            <.icon name="hero-bolt" class="w-6 h-6 text-purple-400" />
          </div>
        </div>
        <div :if={@benchmarks != []} class="mt-3 text-xs text-gray-400">
          Top: {hd(@benchmarks) |> Map.get(:name, "N/A")}
        </div>
        <div :if={@benchmarks == []} class="mt-3 text-xs text-gray-500">
          No benchmark data yet
        </div>
      </div>

      <%!-- Coverage --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Avg Coverage</p>
            <p class="text-2xl font-bold text-white mt-1">{avg_coverage(@coverage)}%</p>
          </div>
          <div class={[
            "p-2.5 rounded-lg",
            if(avg_coverage_float(@coverage) >= 80, do: "bg-green-500/10", else: "bg-yellow-500/10")
          ]}>
            <.icon
              name="hero-shield-check"
              class={"w-6 h-6 #{if(avg_coverage_float(@coverage) >= 80, do: "text-green-400", else: "text-yellow-400")}"}
            />
          </div>
        </div>
        <div class="mt-3 text-xs text-gray-400">
          {length(@coverage)} apps tracked
        </div>
      </div>
    </div>

    <%!-- Quick Glance: Recent Test Results + Top Benchmarks --%>
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <%!-- Recent Test Results --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <h3 class="text-lg font-semibold text-white mb-4">Test Results by App</h3>
        <div :if={@tests.apps == []} class="text-gray-500 text-sm py-8 text-center">
          No test data available. Run tests to populate.
        </div>
        <div :if={@tests.apps != []} class="space-y-3">
          <div :for={app <- Enum.take(@tests.apps, 10)} class="flex items-center justify-between">
            <span class="text-sm text-gray-300 font-mono">{app.app}</span>
            <div class="flex items-center space-x-3">
              <span class="text-xs text-green-400">{Map.get(app, :passed, 0)}</span>
              <span :if={Map.get(app, :failed, 0) > 0} class="text-xs text-red-400">
                {Map.get(app, :failed, 0)}
              </span>
              <span class="text-xs text-gray-500">{format_duration(Map.get(app, :duration_ms, 0))}</span>
            </div>
          </div>
        </div>
      </div>

      <%!-- Top Benchmarks --%>
      <div class="bg-white/[0.03] border border-white/5 rounded-lg p-5">
        <h3 class="text-lg font-semibold text-white mb-4">Top Benchmarks (by IPS)</h3>
        <div :if={@benchmarks == []} class="text-gray-500 text-sm py-8 text-center">
          No benchmark data available. Run benchmarks to populate.
        </div>
        <div :if={@benchmarks != []} class="space-y-3">
          <div :for={bench <- Enum.take(@benchmarks, 10)} class="flex items-center justify-between">
            <span class="text-sm text-gray-300 font-mono truncate max-w-[200px]">{bench.name}</span>
            <div class="flex items-center space-x-3">
              <span class="text-xs text-purple-400">{format_ips(Map.get(bench, :ips, 0))} ips</span>
              <span class="text-xs text-gray-500">{format_memory(Map.get(bench, :memory_kb, 0))}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # -------------------------------------------------------------------
  # Tests Tab
  # -------------------------------------------------------------------

  defp tests_tab(assigns) do
    filtered_apps =
      if assigns.search_query == "" do
        assigns.tests.apps
      else
        query = String.downcase(assigns.search_query)

        Enum.filter(assigns.tests.apps, fn app ->
          app.app |> to_string() |> String.downcase() |> String.contains?(query)
        end)
      end

    sorted_apps = sort_apps(filtered_apps, assigns.sort_field, assigns.sort_dir)
    assigns = Map.put(assigns, :filtered_apps, sorted_apps)

    ~H"""
    <%!-- Search + Info --%>
    <div class="flex items-center justify-between mb-4">
      <div class="flex items-center space-x-4">
        <input
          type="text"
          phx-keyup="search"
          phx-value-query=""
          name="query"
          value={@search_query}
          placeholder="Filter apps..."
          class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg px-3 py-2 w-64 focus:ring-blue-500 focus:border-blue-500"
        />
        <span class="text-xs text-gray-400">
          {length(@filtered_apps)} apps | Last run: {format_last_run(@tests.last_run)}
        </span>
      </div>
    </div>

    <%!-- Test Results Table --%>
    <div class="bg-white/[0.03] border border-white/5 rounded-lg overflow-hidden">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/[0.02]">
          <tr>
            <th class="px-4 py-3 cursor-pointer hover:text-white" phx-click="sort" phx-value-field="app">
              App {sort_indicator(:app, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="passed">
              Passed {sort_indicator(:passed, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="failed">
              Failed {sort_indicator(:failed, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="skipped">
              Skipped {sort_indicator(:skipped, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="total">
              Total {sort_indicator(:total, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="duration_ms">
              Duration {sort_indicator(:duration_ms, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right">Pass Rate</th>
          </tr>
        </thead>
        <tbody>
          <tr :if={@filtered_apps == []}>
            <td colspan="7" class="px-4 py-8 text-center text-gray-500">
              No test results available
            </td>
          </tr>
          <tr
            :for={app <- @filtered_apps}
            class="border-t border-white/5 hover:bg-white/[0.02] transition-colors"
          >
            <td class="px-4 py-3 font-mono text-gray-300">{app.app}</td>
            <td class="px-4 py-3 text-right text-green-400">{Map.get(app, :passed, 0)}</td>
            <td class={[
              "px-4 py-3 text-right",
              if(Map.get(app, :failed, 0) > 0, do: "text-red-400 font-bold", else: "text-gray-500")
            ]}>
              {Map.get(app, :failed, 0)}
            </td>
            <td class={[
              "px-4 py-3 text-right",
              if(Map.get(app, :skipped, 0) > 0, do: "text-yellow-400", else: "text-gray-500")
            ]}>
              {Map.get(app, :skipped, 0)}
            </td>
            <td class="px-4 py-3 text-right text-white">{Map.get(app, :total, 0)}</td>
            <td class="px-4 py-3 text-right text-gray-400">
              {format_duration(Map.get(app, :duration_ms, 0))}
            </td>
            <td class="px-4 py-3 text-right">
              <span class={pass_rate_text_color(app)}>{pass_rate(app)}%</span>
            </td>
          </tr>
        </tbody>
        <tfoot :if={@filtered_apps != []} class="border-t-2 border-white/10 bg-white/[0.02]">
          <tr class="font-semibold">
            <td class="px-4 py-3 text-white">Totals</td>
            <td class="px-4 py-3 text-right text-green-400">{@tests.totals.passed}</td>
            <td class="px-4 py-3 text-right text-red-400">{@tests.totals.failed}</td>
            <td class="px-4 py-3 text-right text-yellow-400">{@tests.totals.skipped}</td>
            <td class="px-4 py-3 text-right text-white">{@tests.totals.total}</td>
            <td class="px-4 py-3 text-right text-gray-400">
              {format_duration(@tests.totals.duration_ms)}
            </td>
            <td class="px-4 py-3 text-right">
              <span class={pass_rate_text_color(@tests.totals)}>{pass_rate(@tests.totals)}%</span>
            </td>
          </tr>
        </tfoot>
      </table>
    </div>
    """
  end

  # -------------------------------------------------------------------
  # Benchmarks Tab
  # -------------------------------------------------------------------

  defp benchmarks_tab(assigns) do
    sorted =
      case assigns.sort_field do
        :ips -> Enum.sort_by(assigns.benchmarks, &Map.get(&1, :ips, 0), sort_fn(assigns.sort_dir))
        :average_ms -> Enum.sort_by(assigns.benchmarks, &Map.get(&1, :average_ms, 0), sort_fn(assigns.sort_dir))
        :median_ms -> Enum.sort_by(assigns.benchmarks, &Map.get(&1, :median_ms, 0), sort_fn(assigns.sort_dir))
        :memory_kb -> Enum.sort_by(assigns.benchmarks, &Map.get(&1, :memory_kb, 0), sort_fn(assigns.sort_dir))
        :name -> Enum.sort_by(assigns.benchmarks, &Map.get(&1, :name, ""), sort_fn(assigns.sort_dir))
        _ -> assigns.benchmarks
      end

    assigns = Map.put(assigns, :sorted_benchmarks, sorted)

    ~H"""
    <div class="bg-white/[0.03] border border-white/5 rounded-lg overflow-hidden">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/[0.02]">
          <tr>
            <th class="px-4 py-3 cursor-pointer hover:text-white" phx-click="sort" phx-value-field="name">
              Benchmark {sort_indicator(:name, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="ips">
              IPS {sort_indicator(:ips, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="average_ms">
              Avg {sort_indicator(:average_ms, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="median_ms">
              Median {sort_indicator(:median_ms, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right cursor-pointer hover:text-white" phx-click="sort" phx-value-field="memory_kb">
              Memory {sort_indicator(:memory_kb, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right">App</th>
          </tr>
        </thead>
        <tbody>
          <tr :if={@sorted_benchmarks == []}>
            <td colspan="6" class="px-4 py-8 text-center text-gray-500">
              No benchmark data available. Run benchmarks to populate.
            </td>
          </tr>
          <tr
            :for={bench <- @sorted_benchmarks}
            class="border-t border-white/5 hover:bg-white/[0.02] transition-colors"
          >
            <td class="px-4 py-3 font-mono text-gray-300 max-w-[300px] truncate">
              {bench.name}
            </td>
            <td class="px-4 py-3 text-right text-purple-400 font-mono">
              {format_ips(Map.get(bench, :ips, 0))}
            </td>
            <td class="px-4 py-3 text-right text-gray-300 font-mono">
              {format_time_us(Map.get(bench, :average_ms, 0))}
            </td>
            <td class="px-4 py-3 text-right text-gray-300 font-mono">
              {format_time_us(Map.get(bench, :median_ms, 0))}
            </td>
            <td class="px-4 py-3 text-right text-gray-400 font-mono">
              {format_memory(Map.get(bench, :memory_kb, 0))}
            </td>
            <td class="px-4 py-3 text-right text-gray-500">
              {Map.get(bench, :app, "-")}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  # -------------------------------------------------------------------
  # Coverage Tab
  # -------------------------------------------------------------------

  defp coverage_tab(assigns) do
    sorted =
      case assigns.sort_field do
        :percentage -> Enum.sort_by(assigns.coverage, &Map.get(&1, :percentage, 0), sort_fn(assigns.sort_dir))
        :lines_covered -> Enum.sort_by(assigns.coverage, &Map.get(&1, :lines_covered, 0), sort_fn(assigns.sort_dir))
        _ -> Enum.sort_by(assigns.coverage, &to_string(&1.app), sort_fn(assigns.sort_dir))
      end

    assigns = Map.put(assigns, :sorted_coverage, sorted)

    ~H"""
    <div class="flex items-center justify-between mb-4">
      <span class="text-sm text-gray-400">{length(@sorted_coverage)} apps with coverage data</span>
      <button
        phx-click="import_coverage"
        class="px-3 py-1.5 text-xs bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition-colors"
      >
        Import from coveralls.json
      </button>
    </div>

    <div class="bg-white/[0.03] border border-white/5 rounded-lg overflow-hidden">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/[0.02]">
          <tr>
            <th class="px-4 py-3 cursor-pointer hover:text-white" phx-click="sort" phx-value-field="app">
              App {sort_indicator(:app, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 cursor-pointer hover:text-white" phx-click="sort" phx-value-field="percentage">
              Coverage {sort_indicator(:percentage, @sort_field, @sort_dir)}
            </th>
            <th
              class="px-4 py-3 text-right cursor-pointer hover:text-white"
              phx-click="sort"
              phx-value-field="lines_covered"
            >
              Lines {sort_indicator(:lines_covered, @sort_field, @sort_dir)}
            </th>
            <th class="px-4 py-3 text-right">Files</th>
          </tr>
        </thead>
        <tbody>
          <tr :if={@sorted_coverage == []}>
            <td colspan="4" class="px-4 py-8 text-center text-gray-500">
              No coverage data. Click "Import from coveralls.json" or run: mix coveralls.json
            </td>
          </tr>
          <tr
            :for={cov <- @sorted_coverage}
            class="border-t border-white/5 hover:bg-white/[0.02] transition-colors"
          >
            <td class="px-4 py-3 font-mono text-gray-300">{cov.app}</td>
            <td class="px-4 py-3">
              <div class="flex items-center space-x-3">
                <div class="w-32 bg-gray-700 rounded-full h-2">
                  <div
                    class={["h-2 rounded-full", coverage_bar_color(Map.get(cov, :percentage, 0))]}
                    style={"width: #{min(Map.get(cov, :percentage, 0), 100)}%"}
                  >
                  </div>
                </div>
                <span class={["text-sm font-mono", coverage_text_color(Map.get(cov, :percentage, 0))]}>
                  {Map.get(cov, :percentage, 0)}%
                </span>
              </div>
            </td>
            <td class="px-4 py-3 text-right text-gray-400">
              {Map.get(cov, :lines_covered, 0)} / {Map.get(cov, :lines_total, 0)}
            </td>
            <td class="px-4 py-3 text-right text-gray-500">
              {Map.get(cov, :files_covered, 0)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  # -------------------------------------------------------------------
  # Helper Functions
  # -------------------------------------------------------------------

  defp tab_label("overview"), do: "Overview"
  defp tab_label("tests"), do: "Test Results"
  defp tab_label("benchmarks"), do: "Benchee Reports"
  defp tab_label("coverage"), do: "Coverage"
  defp tab_label(other), do: String.capitalize(other)

  defp pass_rate(%{total: 0}), do: "0.0"
  defp pass_rate(%{passed: passed, total: total}), do: (passed / total * 100) |> Float.round(1) |> to_string()
  defp pass_rate(_), do: "0.0"

  defp pass_rate_float(%{total: 0}), do: 0.0
  defp pass_rate_float(%{passed: passed, total: total}), do: Float.round(passed / total * 100, 1)
  defp pass_rate_float(_), do: 0.0

  defp pass_rate_color(totals) do
    rate = pass_rate_float(totals)

    cond do
      rate >= 95 -> "bg-green-500"
      rate >= 80 -> "bg-yellow-500"
      true -> "bg-red-500"
    end
  end

  defp pass_rate_text_color(data) do
    rate = pass_rate_float(data)

    cond do
      rate >= 95 -> "text-green-400"
      rate >= 80 -> "text-yellow-400"
      true -> "text-red-400"
    end
  end

  defp avg_coverage([]), do: "0.0"

  defp avg_coverage(coverage) do
    total = Enum.sum(Enum.map(coverage, &Map.get(&1, :percentage, 0)))
    (total / length(coverage)) |> Float.round(1) |> to_string()
  end

  defp avg_coverage_float([]), do: 0.0

  defp avg_coverage_float(coverage) do
    total = Enum.sum(Enum.map(coverage, &Map.get(&1, :percentage, 0)))
    Float.round(total / length(coverage), 1)
  end

  defp coverage_bar_color(pct) when pct >= 90, do: "bg-green-500"
  defp coverage_bar_color(pct) when pct >= 80, do: "bg-blue-500"
  defp coverage_bar_color(pct) when pct >= 60, do: "bg-yellow-500"
  defp coverage_bar_color(_), do: "bg-red-500"

  defp coverage_text_color(pct) when pct >= 90, do: "text-green-400"
  defp coverage_text_color(pct) when pct >= 80, do: "text-blue-400"
  defp coverage_text_color(pct) when pct >= 60, do: "text-yellow-400"
  defp coverage_text_color(_), do: "text-red-400"

  defp format_duration(0), do: "-"
  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms), do: "#{Float.round(ms / 1000, 1)}s"

  defp format_ips(0), do: "0"
  defp format_ips(ips) when ips >= 1_000_000, do: "#{Float.round(ips / 1_000_000, 2)}M"
  defp format_ips(ips) when ips >= 1_000, do: "#{Float.round(ips / 1_000, 1)}K"
  defp format_ips(ips) when is_float(ips), do: ips |> Float.round(2) |> to_string()
  defp format_ips(ips), do: to_string(ips)

  defp format_time_us(0), do: "-"
  defp format_time_us(ms) when ms < 0.001, do: "#{Float.round(ms * 1_000_000, 1)}ns"
  defp format_time_us(ms) when ms < 1, do: "#{Float.round(ms * 1000, 1)}us"
  defp format_time_us(ms) when ms < 1000, do: "#{Float.round(ms, 2)}ms"
  defp format_time_us(ms), do: "#{Float.round(ms / 1000, 2)}s"

  defp format_memory(0), do: "-"
  defp format_memory(kb) when kb >= 1024, do: "#{Float.round(kb / 1024, 1)} MB"
  defp format_memory(kb) when is_float(kb), do: "#{Float.round(kb, 1)} KB"
  defp format_memory(kb), do: "#{kb} KB"

  defp format_last_run(nil), do: "Never"
  defp format_last_run(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
  defp format_last_run(_), do: "Unknown"

  defp sort_indicator(field, current_field, dir) when field == current_field do
    if dir == :asc, do: "^", else: "v"
  end

  defp sort_indicator(_, _, _), do: ""

  defp sort_fn(:asc), do: :asc
  defp sort_fn(:desc), do: :desc

  defp sort_apps(apps, field, dir) do
    Enum.sort_by(
      apps,
      fn app ->
        case field do
          :app -> to_string(app.app)
          f -> Map.get(app, f, 0)
        end
      end,
      sort_fn(dir)
    )
  end
end
