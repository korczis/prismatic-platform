defmodule PrismaticWeb.RoutesDiagnosticsLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Load initial data using BEAM introspection
    socket =
      socket
      |> assign(:page_title, "Routes Diagnostics")
      |> assign(:loading, false)
      |> assign(:snapshot_data, nil)
      |> assign(:coverage_data, nil)
      |> assign(:selected_tab, :snapshot)
      |> load_diagnostics_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_snapshot", _params, socket) do
    {:noreply, socket |> assign(:loading, true) |> load_snapshot_data() |> assign(:loading, false)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_coverage", _params, socket) do
    {:noreply, socket |> assign(:loading, true) |> load_coverage_data() |> assign(:loading, false)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :selected_tab, String.to_existing_atom(tab))}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_snapshot", _params, socket) do
    # Generate JSON download
    snapshot_json = Jason.encode!(socket.assigns.snapshot_data, pretty: true)

    {:reply,
     %{
       download: %{
         filename: "routes_snapshot_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
         content: snapshot_json,
         mime_type: "application/json"
       }
     }, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_coverage", _params, socket) do
    # Generate JSON download
    coverage_json = Jason.encode!(socket.assigns.coverage_data, pretty: true)

    {:reply,
     %{
       download: %{
         filename: "routes_coverage_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
         content: coverage_json,
         mime_type: "application/json"
       }
     }, socket}
  end

  defp load_diagnostics_data(socket) do
    socket
    |> load_snapshot_data()
    |> load_coverage_data()
  end

  defp load_snapshot_data(socket) do
    # Use direct BEAM introspection (same as controller)
    routes =
      PrismaticWeb.Router
      |> Phoenix.Router.routes()
      |> Enum.map(fn route ->
        %{
          verb: route.verb |> to_string() |> String.upcase(),
          path: route.path,
          controller: route.plug |> inspect() |> String.replace("Elixir.", ""),
          action: to_string(route.plug_opts),
          helper: to_string(route.helper)
        }
      end)
      |> Enum.sort_by(& &1.path)

    snapshot = %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_routes: length(routes),
      routes: routes
    }

    assign(socket, :snapshot_data, snapshot)
  end

  defp load_coverage_data(socket) do
    # Use direct BEAM introspection + filesystem analysis (same as controller)
    routes = get_all_routes()
    test_files = find_all_test_files()
    coverage_data = analyze_coverage(routes, test_files)

    assign(socket, :coverage_data, coverage_data)
  end

  defp get_all_routes do
    PrismaticWeb.Router
    |> Phoenix.Router.routes()
    |> Enum.filter(fn route ->
      not is_nil(route.plug_opts) and route.plug_opts != :not_found
    end)
    |> Enum.map(fn route ->
      controller = route.plug |> inspect() |> String.replace("Elixir.", "")
      action = to_string(route.plug_opts)

      %{
        verb: route.verb |> to_string() |> String.upcase(),
        path: route.path,
        controller: controller,
        action: action,
        test_key: "#{controller}##{action}"
      }
    end)
  end

  defp find_all_test_files do
    test_dirs = [
      "apps/prismatic_web/test",
      "test"
    ]

    test_dirs
    |> Enum.flat_map(fn dir ->
      if File.dir?(dir) do
        list_test_files_via_git(dir)
      else
        []
      end
    end)
    |> Enum.map(fn file ->
      case File.read(file) do
        {:ok, content} -> content
        {:error, _reason} -> ""
      end
    end)
  end

  defp list_test_files_via_git(base_path) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path <> "/"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, "_test.exs"))

      _ ->
        []
    end
  end

  defp analyze_coverage(routes, test_files) do
    test_content = Enum.join(test_files, "\n")

    routes_with_coverage =
      Enum.map(routes, fn route ->
        has_test =
          test_content =~ route.controller or
            test_content =~ route.action or
            test_content =~ route.path

        Map.put(route, :has_test, has_test)
      end)

    covered = Enum.count(routes_with_coverage, & &1.has_test)
    total = length(routes_with_coverage)
    percentage = if total > 0, do: Float.round(covered / total * 100, 2), else: 0.0

    missing_tests = Enum.reject(routes_with_coverage, & &1.has_test)

    %{
      total_routes: total,
      covered_routes: covered,
      uncovered_routes: total - covered,
      coverage_percentage: percentage,
      routes: routes_with_coverage,
      missing_tests: missing_tests,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">Routes Diagnostics</h1>
        <p class="text-gray-600 dark:text-gray-400">
          BEAM Introspection powered routes analysis and testing coverage
        </p>
      </div>
      
    <!-- Tab Navigation -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="-mb-px flex space-x-8">
          <button
            phx-click="select_tab"
            phx-value-tab="snapshot"
            class={[
              "py-4 px-1 border-b-2 font-medium text-sm",
              if(@selected_tab == :snapshot,
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            📊 Routes Snapshot
          </button>
          <button
            phx-click="select_tab"
            phx-value-tab="coverage"
            class={[
              "py-4 px-1 border-b-2 font-medium text-sm",
              if(@selected_tab == :coverage,
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            ✅ Test Coverage
          </button>
        </nav>
      </div>
      
    <!-- Snapshot Tab -->
      <div :if={@selected_tab == :snapshot} class="space-y-6">
        <!-- Summary Cards -->
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Routes</div>
            <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
              {(@snapshot_data && @snapshot_data.total_routes) || 0}
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Generated At</div>
            <div class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
              {(@snapshot_data && format_timestamp(@snapshot_data.generated_at)) || "N/A"}
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Actions</div>
            <div class="mt-2 space-x-2">
              <button
                phx-click="refresh_snapshot"
                class="bg-blue-500 hover:bg-blue-600 text-white px-4 py-2 rounded text-sm font-medium"
                disabled={@loading}
              >
                🔄 Refresh
              </button>
              <button
                phx-click="download_snapshot"
                class="bg-green-500 hover:bg-green-600 text-white px-4 py-2 rounded text-sm font-medium"
              >
                💾 Download
              </button>
            </div>
          </div>
        </div>
        
    <!-- Routes Table -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">All Routes</h3>
          </div>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Verb
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Path
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Controller
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Action
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= if @snapshot_data && @snapshot_data.routes do %>
                  <%= for route <- Enum.take(@snapshot_data.routes, 100) do %>
                    <tr>
                      <td class="px-6 py-4 whitespace-nowrap">
                        <span class={[
                          "px-2 py-1 text-xs font-medium rounded",
                          verb_color_class(route.verb)
                        ]}>
                          {route.verb}
                        </span>
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-900 dark:text-white font-mono">
                        {route.path}
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {route.controller}
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {route.action}
                      </td>
                    </tr>
                  <% end %>
                <% else %>
                  <tr>
                    <td colspan="4" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                      Loading routes...
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
          <%= if @snapshot_data && length(@snapshot_data.routes) > 100 do %>
            <div class="px-6 py-4 bg-gray-50 dark:bg-gray-900 text-sm text-gray-500 dark:text-gray-400">
              Showing first 100 of {@snapshot_data.total_routes} routes. Download full snapshot for complete data.
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Coverage Tab -->
      <div :if={@selected_tab == :coverage} class="space-y-6">
        <!-- Coverage Summary Cards -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Routes</div>
            <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
              {(@coverage_data && @coverage_data.total_routes) || 0}
            </div>
          </div>

          <div class="bg-green-50 dark:bg-green-900/20 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-green-600 dark:text-green-400">Covered</div>
            <div class="mt-2 text-3xl font-bold text-green-700 dark:text-green-300">
              {(@coverage_data && @coverage_data.covered_routes) || 0}
            </div>
          </div>

          <div class="bg-red-50 dark:bg-red-900/20 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-red-600 dark:text-red-400">Uncovered</div>
            <div class="mt-2 text-3xl font-bold text-red-700 dark:text-red-300">
              {(@coverage_data && @coverage_data.uncovered_routes) || 0}
            </div>
          </div>

          <div class="bg-blue-50 dark:bg-blue-900/20 rounded-lg shadow p-6">
            <div class="text-sm font-medium text-blue-600 dark:text-blue-400">Coverage %</div>
            <div class="mt-2 text-3xl font-bold text-blue-700 dark:text-blue-300">
              {(@coverage_data && @coverage_data.coverage_percentage) || 0}%
            </div>
          </div>
        </div>
        
    <!-- Actions -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="space-x-2">
            <button
              phx-click="refresh_coverage"
              class="bg-blue-500 hover:bg-blue-600 text-white px-4 py-2 rounded text-sm font-medium"
              disabled={@loading}
            >
              🔄 Refresh Coverage
            </button>
            <button
              phx-click="download_coverage"
              class="bg-green-500 hover:bg-green-600 text-white px-4 py-2 rounded text-sm font-medium"
            >
              💾 Download Report
            </button>
          </div>
        </div>
        
    <!-- Missing Tests -->
        <%= if @coverage_data && @coverage_data.uncovered_routes > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Routes Without Tests ({@coverage_data.uncovered_routes})
              </h3>
            </div>
            <div class="overflow-x-auto">
              <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-900">
                  <tr>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Verb
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Path
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Controller
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Action
                    </th>
                  </tr>
                </thead>
                <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                  <%= for route <- @coverage_data.missing_tests do %>
                    <tr>
                      <td class="px-6 py-4 whitespace-nowrap">
                        <span class={[
                          "px-2 py-1 text-xs font-medium rounded",
                          verb_color_class(route.verb)
                        ]}>
                          {route.verb}
                        </span>
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-900 dark:text-white font-mono">
                        {route.path}
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {route.controller}
                      </td>
                      <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {route.action}
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
            <div class="px-6 py-4 bg-gray-50 dark:bg-gray-900 text-sm text-gray-500 dark:text-gray-400">
              💡 Tip: Run <code class="bg-gray-200 dark:bg-gray-700 px-2 py-1 rounded">mix routes.scaffold</code>
              to generate test files for these routes
            </div>
          </div>
        <% else %>
          <div class="bg-green-50 dark:bg-green-900/20 rounded-lg shadow p-6 text-center">
            <div class="text-green-600 dark:text-green-400 text-lg font-semibold">
              ✅ All routes have tests!
            </div>
            <div class="mt-2 text-gray-600 dark:text-gray-400">
              Great job maintaining test coverage!
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp verb_color_class("GET"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp verb_color_class("POST"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp verb_color_class("PUT"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp verb_color_class("PATCH"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp verb_color_class("DELETE"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp verb_color_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_timestamp(iso8601_string) when is_binary(iso8601_string) do
    case DateTime.from_iso8601(iso8601_string) do
      {:ok, dt, _offset} -> Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
      _ -> iso8601_string
    end
  end

  defp format_timestamp(_), do: "N/A"
end
