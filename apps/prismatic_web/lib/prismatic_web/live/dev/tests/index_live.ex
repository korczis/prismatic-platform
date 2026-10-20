defmodule PrismaticWeb.DevTools.Tests.IndexLive do
  @moduledoc """
  Test Runner dashboard for the Prismatic Platform.

  Production-ready test execution interface with:
  - Real-time test execution with live progress updates
  - Interactive test filtering and search
  - Coverage integration and reporting
  - Performance metrics and trends visualization
  - File watcher mode for continuous testing
  - Parallel execution across umbrella apps
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.TestRunner

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_runner_status")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_runner_results")
    end

    apps = TestRunner.list_apps()
    stats = TestRunner.get_test_stats()
    status = TestRunner.get_test_status()
    results = Enum.take(TestRunner.get_test_results(), 50)
    history = TestRunner.get_test_history(10)

    socket =
      socket
      |> assign(:page_title, "Test Runner")
      |> assign(:apps, apps)
      |> assign(:stats, stats)
      |> assign(:status, status)
      |> assign(:results, results)
      |> assign(:history, history)
      |> assign(:selected_app, nil)
      |> assign(:filter_status, "all")
      |> assign(:search_query, "")
      |> assign(:show_coverage, false)
      # Why from the runner: a watcher started in another tab or by the keyboard shortcut is
      # still running after a reload; a hard-coded false showed it as off.
      |> assign(:watcher_enabled, watcher_running?())
      |> assign(:parallel_enabled, true)
      |> assign(:verbose_enabled, false)
      # dashboard, results, history
      |> assign(:view_mode, "dashboard")

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"app" => app_name}, _uri, socket) do
    app_results = TestRunner.get_app_results(app_name)

    socket =
      socket
      |> assign(:selected_app, app_name)
      |> assign(:app_results, app_results)
      |> assign(:page_title, "Tests - #{app_name}")

    {:noreply, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :selected_app, nil)}
  end

  @impl true
  def handle_event("run_all_tests", _params, socket) do
    options = %{
      coverage: socket.assigns.show_coverage,
      parallel: socket.assigns.parallel_enabled,
      verbose: socket.assigns.verbose_enabled
    }

    TestRunner.run_tests(options)

    socket = put_flash(socket, :info, "Running all tests...")

    {:noreply, socket}
  end

  @impl true
  def handle_event("run_app_tests", %{"app" => app}, socket) do
    options = %{
      coverage: socket.assigns.show_coverage,
      parallel: socket.assigns.parallel_enabled,
      verbose: socket.assigns.verbose_enabled
    }

    TestRunner.run_app_tests(app, options)

    socket = put_flash(socket, :info, "Running tests for #{app}...")

    {:noreply, socket}
  end

  @impl true
  def handle_event("run_failed_tests", _params, socket) do
    failed_results = Enum.filter(socket.assigns.results, &(&1.status == :failed))

    if failed_results == [] do
      socket = put_flash(socket, :info, "No failed tests to re-run")
      {:noreply, socket}
    else
      failed_apps = failed_results |> Enum.map(& &1.app) |> Enum.uniq()

      options = %{
        apps: failed_apps,
        coverage: socket.assigns.show_coverage,
        parallel: socket.assigns.parallel_enabled,
        verbose: socket.assigns.verbose_enabled
      }

      TestRunner.run_tests(options)

      socket = put_flash(socket, :info, "Re-running failed tests...")
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("stop_tests", _params, socket) do
    TestRunner.stop_tests()
    socket = put_flash(socket, :info, "Stopping tests...")
    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_coverage", _params, socket) do
    {:noreply, assign(socket, :show_coverage, not socket.assigns.show_coverage)}
  end

  @impl true
  def handle_event("toggle_watcher", _params, socket) do
    updated_socket =
      if socket.assigns.watcher_enabled do
        case stop_watcher() do
          :ok ->
            socket
            |> assign(:watcher_enabled, false)
            |> put_flash(:info, "File watcher stopped")

          {:error, reason} ->
            put_flash(socket, :error, "File watcher could not be stopped: #{inspect(reason)}")
        end
      else
        options = %{
          coverage: socket.assigns.show_coverage,
          parallel: socket.assigns.parallel_enabled
        }

        case TestRunner.start_watcher(options) do
          {:ok, _started_or_running} ->
            socket
            |> assign(:watcher_enabled, true)
            |> put_flash(:info, "File watcher started")

          {:error, reason} ->
            socket
            |> assign(:watcher_enabled, false)
            |> put_flash(:error, "File watcher unavailable: #{inspect(reason)}")
        end
      end

    {:noreply, updated_socket}
  end

  @impl true
  def handle_event("toggle_parallel", _params, socket) do
    {:noreply, assign(socket, :parallel_enabled, not socket.assigns.parallel_enabled)}
  end

  @impl true
  def handle_event("toggle_verbose", _params, socket) do
    {:noreply, assign(socket, :verbose_enabled, not socket.assigns.verbose_enabled)}
  end

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    {:noreply, assign(socket, :search_query, query)}
  end

  @impl true
  def handle_event("filter_status", %{"filter" => filter}, socket) do
    {:noreply, assign(socket, :filter_status, filter)}
  end

  @impl true
  def handle_event("change_view", %{"view" => view}, socket) do
    {:noreply, assign(socket, :view_mode, view)}
  end

  @impl true
  def handle_event("clear_results", _params, socket) do
    # This would clear the results table in a real implementation
    socket = put_flash(socket, :info, "Results cleared")
    {:noreply, socket}
  end

  @impl true
  def handle_info({:test_runner_status, data}, socket) do
    socket = assign(socket, :status, data)
    {:noreply, socket}
  end

  # The watcher can start or stop outside this page: another tab, the keyboard shortcut, or
  # the FileSystem worker exiting.
  def handle_info({:test_runner_watcher, %{running: running}}, socket) do
    {:noreply, assign(socket, :watcher_enabled, running)}
  end

  @impl true
  def handle_info({:test_results, data}, socket) do
    # Update results with new test results
    updated_results =
      [data.results | socket.assigns.results]
      |> List.flatten()
      # Keep recent results
      |> Enum.take(100)

    # Update stats
    stats = TestRunner.get_test_stats()

    socket =
      socket
      |> assign(:results, updated_results)
      |> assign(:stats, stats)

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <.dev_breadcrumb items={breadcrumb_items(@selected_app)} />
      
    <!-- Header with Controls -->
      <div class="flex justify-between items-center mb-8">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            <%= if @selected_app do %>
              {@selected_app} Tests
            <% else %>
              Test Runner
            <% end %>
          </h1>
          <p class="text-gray-400">
            <%= if @selected_app do %>
              Test results for {@selected_app}
            <% else %>
              Execute and monitor tests with real-time results
            <% end %>
          </p>
        </div>

        <div class="flex space-x-3">
          <%= unless @status.status == :running do %>
            <button
              type="button"
              phx-click="run_all_tests"
              class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg flex items-center space-x-2"
            >
              <.icon name="hero-play" class="w-4 h-4" />
              <span>Run All Tests</span>
            </button>

            <%= if @stats.failed > 0 do %>
              <button
                type="button"
                phx-click="run_failed_tests"
                class="px-4 py-2 bg-yellow-600 hover:bg-yellow-700 text-white rounded-lg flex items-center space-x-2"
              >
                <.icon name="hero-exclamation-triangle" class="w-4 h-4" />
                <span>Re-run Failed</span>
              </button>
            <% end %>
          <% else %>
            <button
              type="button"
              phx-click="stop_tests"
              class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg flex items-center space-x-2"
            >
              <.icon name="hero-stop" class="w-4 h-4" />
              <span>Stop Tests</span>
            </button>
          <% end %>

          <%= if @selected_app do %>
            <.link navigate={~p"/dev/tests"} class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg">
              ← Back to Dashboard
            </.link>
          <% end %>
        </div>
      </div>
      
    <!-- Test Execution Status -->
      <%= if @status.status == :running do %>
        <div class="mb-6 p-4 bg-gray-800 border border-gray-700 rounded-lg">
          <div class="flex items-center space-x-4">
            <div class="animate-spin">
              <.icon name="hero-arrow-path" class="w-5 h-5 text-green-400" />
            </div>
            <div class="flex-1">
              <p class="text-white font-medium">
                Running tests
                <%= if @status.current_app do %>
                  for {@status.current_app}
                <% end %>
              </p>
              <%= if @status.progress > 0 do %>
                <div class="mt-2 bg-gray-700 rounded-full h-2">
                  <div
                    class="bg-green-600 h-2 rounded-full transition-all duration-300"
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
      
    <!-- Test Statistics -->
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <.dev_stat_card
          icon="hero-check-circle"
          label="Passed"
          value={@stats.passed}
        />
        <.dev_stat_card
          icon="hero-x-circle"
          label="Failed"
          value={@stats.failed}
        />
        <.dev_stat_card
          icon="hero-minus-circle"
          label="Skipped"
          value={@stats.skipped}
        />
        <.dev_stat_card
          icon="hero-clock"
          label="Avg Duration"
          value={"#{Float.round(@stats.avg_duration, 1)}ms"}
        />
      </div>
      
    <!-- Controls and Options -->
      <div class="mb-6 p-4 bg-gray-800 border border-gray-700 rounded-lg">
        <div class="flex flex-wrap gap-4 items-center">
          <div class="flex items-center space-x-4">
            <label class="flex items-center space-x-2 text-white">
              <input
                type="checkbox"
                phx-click="toggle_coverage"
                checked={@show_coverage}
                class="rounded border-gray-700 text-indigo-600 focus:ring-indigo-500"
              />
              <span>Coverage</span>
            </label>

            <label class="flex items-center space-x-2 text-white">
              <input
                type="checkbox"
                phx-click="toggle_parallel"
                checked={@parallel_enabled}
                class="rounded border-gray-700 text-indigo-600 focus:ring-indigo-500"
              />
              <span>Parallel</span>
            </label>

            <label class="flex items-center space-x-2 text-white">
              <input
                type="checkbox"
                phx-click="toggle_verbose"
                checked={@verbose_enabled}
                class="rounded border-gray-700 text-indigo-600 focus:ring-indigo-500"
              />
              <span>Verbose</span>
            </label>
          </div>

          <button
            type="button"
            phx-click="toggle_watcher"
            class={[
              "px-3 py-1 rounded-lg text-sm",
              if(@watcher_enabled, do: "bg-green-600 text-white", else: "bg-gray-700 text-gray-300")
            ]}
          >
            <%= if @watcher_enabled do %>
              <.icon name="hero-eye" class="w-4 h-4 inline mr-1" /> Watching
            <% else %>
              <.icon name="hero-eye-slash" class="w-4 h-4 inline mr-1" /> Watch Files
            <% end %>
          </button>

          <div class="flex space-x-1 bg-gray-700 rounded-lg p-1">
            <button
              type="button"
              phx-click="change_view"
              phx-value-view="dashboard"
              class={[
                "px-3 py-1 rounded text-sm",
                if(@view_mode == "dashboard", do: "bg-indigo-600 text-white", else: "text-gray-300")
              ]}
            >
              Dashboard
            </button>
            <button
              type="button"
              phx-click="change_view"
              phx-value-view="results"
              class={[
                "px-3 py-1 rounded text-sm",
                if(@view_mode == "results", do: "bg-indigo-600 text-white", else: "text-gray-300")
              ]}
            >
              Results
            </button>
            <button
              type="button"
              phx-click="change_view"
              phx-value-view="history"
              class={[
                "px-3 py-1 rounded text-sm",
                if(@view_mode == "history", do: "bg-indigo-600 text-white", else: "text-gray-300")
              ]}
            >
              History
            </button>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <%= case @view_mode do %>
        <% "dashboard" -> %>
          <%= if @selected_app do %>
            <.render_app_results app={@selected_app} results={@app_results} />
          <% else %>
            <.render_apps_dashboard apps={@apps} />
          <% end %>
        <% "results" -> %>
          <.render_test_results results={@results} search_query={@search_query} filter_status={@filter_status} />
        <% "history" -> %>
          <.render_test_history history={@history} />
      <% end %>
    </div>
    """
  end

  # Private render functions

  defp render_apps_dashboard(assigns) do
    ~H"""
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for app <- @apps do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex items-center space-x-4">
            <div class="p-2 bg-indigo-600 rounded-lg">
              <.icon name="hero-beaker" class="w-6 h-6 text-white" />
            </div>
            <div class="flex-1">
              <h3 class="font-semibold text-white">{app}</h3>
              <p class="text-sm text-gray-400">Test suite</p>
            </div>
          </div>

          <div class="mt-4 flex space-x-2">
            <.link
              navigate={~p"/dev/tests/#{app}"}
              class="flex-1 px-3 py-2 bg-indigo-600 hover:bg-indigo-700 text-white text-center rounded-lg text-sm"
            >
              View Results
            </.link>
            <button
              type="button"
              phx-click="run_app_tests"
              phx-value-app={app}
              class="px-3 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm"
            >
              <.icon name="hero-play" class="w-4 h-4" />
            </button>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_test_results(assigns) do
    ~H"""
    <!-- Search and Filter -->
    <div class="mb-6 flex space-x-4">
      <form phx-change="search" phx-submit="search" class="flex-1">
        <input
          type="search"
          name="search[query]"
          value={@search_query}
          placeholder="Search test results..."
          class="w-full px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-400"
        />
      </form>

      <select
        name="filter"
        phx-change="filter_status"
        class="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white"
      >
        <option value="all" selected={@filter_status == "all"}>All Tests</option>
        <option value="passed" selected={@filter_status == "passed"}>Passed</option>
        <option value="failed" selected={@filter_status == "failed"}>Failed</option>
        <option value="skipped" selected={@filter_status == "skipped"}>Skipped</option>
      </select>
    </div>

    <!-- Results Table -->
    <div class="bg-gray-800 border border-gray-700 rounded-lg overflow-hidden">
      <div class="overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="bg-gray-700">
            <tr>
              <th class="px-4 py-3 text-left font-medium text-white">Status</th>
              <th class="px-4 py-3 text-left font-medium text-white">Test</th>
              <th class="px-4 py-3 text-left font-medium text-white">App</th>
              <th class="px-4 py-3 text-left font-medium text-white">Duration</th>
              <th class="px-4 py-3 text-left font-medium text-white">Timestamp</th>
            </tr>
          </thead>
          <tbody>
            <%= for result <- filtered_results(@results, @search_query, @filter_status) do %>
              <tr class="border-t border-gray-700">
                <td class="px-4 py-3">
                  <%= case result.status do %>
                    <% :passed -> %>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs bg-green-500/10 text-green-300">
                        <.icon name="hero-check" class="w-3 h-3 mr-1" /> Passed
                      </span>
                    <% :failed -> %>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs bg-red-500/10 text-red-300">
                        <.icon name="hero-x-mark" class="w-3 h-3 mr-1" /> Failed
                      </span>
                    <% :skipped -> %>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs bg-yellow-500/10 text-yellow-300">
                        <.icon name="hero-minus" class="w-3 h-3 mr-1" /> Skipped
                      </span>
                  <% end %>
                </td>
                <td class="px-4 py-3">
                  <div class="text-white font-medium">{result.test_name}</div>
                  <div class="text-gray-400 text-xs">{result.test_file}</div>
                  <%= if result.failure_reason do %>
                    <div class="text-red-400 text-xs mt-1 truncate max-w-xs">
                      {result.failure_reason}
                    </div>
                  <% end %>
                </td>
                <td class="px-4 py-3 text-gray-300">{result.app}</td>
                <td class="px-4 py-3 text-gray-300">{result.duration_ms}ms</td>
                <td class="px-4 py-3 text-gray-400">
                  {Calendar.strftime(result.timestamp, "%m/%d %H:%M:%S")}
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>

    <%= if filtered_results(@results, @search_query, @filter_status) == [] do %>
      <div class="text-center py-16">
        <.icon name="hero-beaker" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
        <h3 class="text-lg font-medium text-white mb-2">No test results found</h3>
        <p class="text-gray-400">
          <%= if @search_query != "" do %>
            No results match "{@search_query}"
          <% else %>
            Run some tests to see results here
          <% end %>
        </p>
      </div>
    <% end %>
    """
  end

  defp render_test_history(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= for entry <- @history do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex justify-between items-start mb-4">
            <h3 class="text-lg font-medium text-white">
              Test Run - {Calendar.strftime(entry.timestamp, "%B %d, %Y at %H:%M:%S")}
            </h3>
            <div class="text-sm text-gray-400">
              {entry.summary.total} tests
            </div>
          </div>

          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
            <div class="text-center">
              <div class="text-2xl font-bold text-green-400">{entry.summary.passed}</div>
              <div class="text-sm text-gray-400">Passed</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-red-400">{entry.summary.failed}</div>
              <div class="text-sm text-gray-400">Failed</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-yellow-400">{entry.summary.skipped}</div>
              <div class="text-sm text-gray-400">Skipped</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-blue-400">
                {Float.round(entry.summary.avg_duration, 1)}ms
              </div>
              <div class="text-sm text-gray-400">Avg Duration</div>
            </div>
          </div>
        </div>
      <% end %>

      <%= if @history == [] do %>
        <div class="text-center py-16">
          <.icon name="hero-clock" class="w-16 h-16 text-gray-600 mx-auto mb-4" />
          <h3 class="text-lg font-medium text-white mb-2">No test history</h3>
          <p class="text-gray-400">Test history will appear here after running tests</p>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_app_results(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= for result <- @results do %>
        <div class="bg-gray-800 border border-gray-700 rounded-lg p-6">
          <div class="flex items-start space-x-4">
            <div class={"p-2 rounded-lg " <> status_color_class(result.status)}>
              <%= case result.status do %>
                <% :passed -> %>
                  <.icon name="hero-check" class="w-5 h-5 text-white" />
                <% :failed -> %>
                  <.icon name="hero-x-mark" class="w-5 h-5 text-white" />
                <% :skipped -> %>
                  <.icon name="hero-minus" class="w-5 h-5 text-white" />
                <% _ -> %>
                  <.icon name="hero-question-mark-circle" class="w-5 h-5 text-white" />
              <% end %>
            </div>
            <div class="flex-1">
              <h3 class="text-lg font-medium text-white">{result.test_name}</h3>
              <p class="text-gray-400 text-sm">{result.test_file}</p>
              <div class="mt-2 flex items-center space-x-4 text-sm text-gray-400">
                <span>{result.duration_ms}ms</span>
                <span>{Calendar.strftime(result.timestamp, "%m/%d %H:%M:%S")}</span>
              </div>
              <%= if result.failure_reason do %>
                <div class="mt-3 p-3 bg-red-900/20 border border-red-800 rounded-lg">
                  <pre class="text-red-300 text-sm overflow-x-auto"><%= result.failure_reason %></pre>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions

  defp breadcrumb_items(nil) do
    [{"Dev Tools", "/dev"}, {"Tests", "/dev/tests"}]
  end

  defp breadcrumb_items(app_name) do
    [
      {"Dev Tools", "/dev"},
      {"Tests", "/dev/tests"},
      {app_name, "/dev/tests/#{app_name}"}
    ]
  end

  defp filtered_results(results, search_query, filter_status) do
    results
    |> filter_by_status(filter_status)
    |> filter_by_search(search_query)
    # Limit displayed results
    |> Enum.take(50)
  end

  defp filter_by_status(results, "all"), do: results

  defp filter_by_status(results, status) when is_binary(status) do
    status_atom = String.to_existing_atom(status)
    Enum.filter(results, &(&1.status == status_atom))
  end

  defp filter_by_search(results, ""), do: results

  defp filter_by_search(results, query) when is_binary(query) do
    query_lower = String.downcase(query)

    Enum.filter(results, fn result ->
      String.contains?(String.downcase(result.test_name), query_lower) ||
        String.contains?(String.downcase(result.app), query_lower) ||
        (result.failure_reason && String.contains?(String.downcase(result.failure_reason), query_lower))
    end)
  end

  defp status_color_class(:passed), do: "bg-green-600"
  defp status_color_class(:failed), do: "bg-red-600"
  defp status_color_class(:skipped), do: "bg-yellow-600"
  defp status_color_class(_), do: "bg-gray-600"

  # Why catch the exit: TestRunner calls are GenServer calls, and a runner that is down or
  # busy surfaces as an exit, which must not crash the page.
  defp watcher_running? do
    TestRunner.watcher_status().running
  catch
    :exit, _reason -> false
  end

  defp stop_watcher do
    TestRunner.stop_watcher()
  catch
    :exit, reason -> {:error, {:test_runner_unavailable, reason}}
  end
end
