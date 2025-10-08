defmodule PrismaticWeb.RouteStatusLive do
  @moduledoc """
  LiveView for checking the status of all routes in the application.
  Provides a comprehensive overview of which routes are working and which have issues.
  """

  use PrismaticWeb, :live_view

  @routes_to_check [
    %{path: "/", name: "Landing Page", description: "Main landing page"},
    %{path: "/singularity", name: "Singularity", description: "AI Singularity interface"},
    %{path: "/dashboard", name: "Dashboard", description: "System health dashboard"},
    %{path: "/blackboard", name: "Blackboard", description: "Knowledge management system"},
    %{path: "/llm", name: "LLM Interface", description: "Language model management"},
    %{path: "/prompt-ide", name: "Prompt IDE", description: "Prompt engineering environment"},
    %{path: "/mcp", name: "MCP Dashboard", description: "Model Context Protocol monitoring"},
    %{path: "/cognition", name: "Cognition", description: "Traits and modalities system"},
    %{path: "/validation", name: "Validation", description: "Validation orchestrator"},
    %{path: "/agents", name: "Agent Registry", description: "Agent management system"},
    %{path: "/agents/management", name: "Agent Management", description: "Agent operations"},
    %{path: "/societies", name: "Societies", description: "Agent collaboration groups"},
    %{path: "/mirror", name: "System Mirror", description: "System introspection"},
    %{path: "/labs", name: "Concept Labs", description: "Experimental features"},
    %{path: "/apps", name: "Apps Catalog", description: "Application registry"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:routes, @routes_to_check)
     |> assign(:checking, false)
     |> assign(:results, %{})
     |> assign(:overall_status, :unknown)}
  end

  @impl true
  def handle_event("check_all", _params, socket) do
    send(self(), :check_routes)
    {:noreply, assign(socket, :checking, true)}
  end

  @impl true
  def handle_event("check_route", %{"path" => path}, socket) do
    result = check_single_route(path)
    results = Map.put(socket.assigns.results, path, result)

    {:noreply,
     socket
     |> assign(:results, results)
     |> update_overall_status()}
  end

  @impl true
  def handle_info(:check_routes, socket) do
    results =
      Map.new(@routes_to_check, fn route ->
        result = check_single_route(route.path)
        {route.path, result}
      end)

    {:noreply,
     socket
     |> assign(:results, results)
     |> assign(:checking, false)
     |> update_overall_status()}
  end

  defp check_single_route(path) do
    conn = Phoenix.ConnTest.build_conn()

    case Phoenix.LiveViewTest.live(conn, path) do
      {:ok, _view, _html} ->
        %{status: :ok, message: "Route loaded successfully"}

      {:error, {:redirect, %{to: redirect_path}}} ->
        %{status: :redirect, message: "Redirects to #{redirect_path}"}

      {:error, {:live_redirect, %{to: redirect_path}}} ->
        %{status: :redirect, message: "Live redirects to #{redirect_path}"}

      error ->
        %{status: :error, message: inspect(error)}
    end
  rescue
    e ->
      %{status: :error, message: Exception.message(e)}
  catch
    :error, %Phoenix.Router.NoRouteError{} ->
      %{status: :not_found, message: "Route not defined"}

    kind, reason ->
      %{status: :error, message: "#{kind}: #{inspect(reason)}"}
  end

  defp update_overall_status(socket) do
    total = map_size(socket.assigns.results)

    if total == 0 do
      assign(socket, :overall_status, :unknown)
    else
      ok_count =
        Enum.count(socket.assigns.results, fn {_path, result} -> result.status == :ok end)

      percentage = round(ok_count / total * 100)

      status =
        cond do
          percentage == 100 -> :healthy
          percentage >= 80 -> :mostly_healthy
          percentage >= 50 -> :degraded
          true -> :critical
        end

      assign(socket, :overall_status, status)
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 py-8">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-8">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Route Status Check
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Check the status of all LiveView routes in the application
              </p>
            </div>

            <div class="flex items-center space-x-4">
              <div class="text-center">
                <div class={[
                  "text-3xl font-bold",
                  status_color_class(@overall_status)
                ]}>
                  {overall_status_text(@overall_status)}
                </div>
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  Overall Status
                </div>
              </div>

              <button
                phx-click="check_all"
                disabled={@checking}
                class={[
                  "px-4 py-2 rounded-lg text-white font-medium",
                  "transition-all duration-200",
                  if(@checking,
                    do: "bg-gray-400 cursor-not-allowed",
                    else: "bg-blue-600 hover:bg-blue-700"
                  )
                ]}
              >
                <%= if @checking do %>
                  <span class="flex items-center">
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
                    Checking...
                  </span>
                <% else %>
                  Check All Routes
                <% end %>
              </button>
            </div>
          </div>
        </div>
        
    <!-- Routes Table -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-700">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Route
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Name
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Description
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Result
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for route <- @routes do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4 whitespace-nowrap">
                    <%= if result = @results[route.path] do %>
                      <span class={[
                        "inline-flex h-3 w-3 rounded-full",
                        status_dot_class(result.status)
                      ]} />
                    <% else %>
                      <span class="inline-flex h-3 w-3 rounded-full bg-gray-300 dark:bg-gray-600" />
                    <% end %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <code class="text-sm font-mono text-gray-900 dark:text-gray-100">
                      {route.path}
                    </code>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    {route.name}
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                    {route.description}
                  </td>
                  <td class="px-6 py-4 text-sm">
                    <%= if result = @results[route.path] do %>
                      <span class={status_text_class(result.status)}>
                        {result.message}
                      </span>
                    <% else %>
                      <span class="text-gray-400 dark:text-gray-500">
                        Not checked
                      </span>
                    <% end %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm">
                    <div class="flex items-center space-x-2">
                      <button
                        phx-click="check_route"
                        phx-value-path={route.path}
                        class="text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        Check
                      </button>
                      <a
                        href={route.path}
                        target="_blank"
                        class="text-gray-600 hover:text-gray-800 dark:text-gray-400 dark:hover:text-gray-300"
                      >
                        Visit →
                      </a>
                    </div>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
        
    <!-- Legend -->
        <div class="mt-8 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-4">
            Status Legend
          </h3>
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
            <div class="flex items-center space-x-2">
              <span class="inline-flex h-3 w-3 rounded-full bg-green-500" />
              <span class="text-gray-600 dark:text-gray-400">OK - Route works</span>
            </div>
            <div class="flex items-center space-x-2">
              <span class="inline-flex h-3 w-3 rounded-full bg-yellow-500" />
              <span class="text-gray-600 dark:text-gray-400">Redirect - Route redirects</span>
            </div>
            <div class="flex items-center space-x-2">
              <span class="inline-flex h-3 w-3 rounded-full bg-red-500" />
              <span class="text-gray-600 dark:text-gray-400">Error - Route has issues</span>
            </div>
            <div class="flex items-center space-x-2">
              <span class="inline-flex h-3 w-3 rounded-full bg-gray-500" />
              <span class="text-gray-600 dark:text-gray-400">Not Found - Route undefined</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp status_dot_class(:ok), do: "bg-green-500"
  defp status_dot_class(:redirect), do: "bg-yellow-500"
  defp status_dot_class(:error), do: "bg-red-500"
  defp status_dot_class(:not_found), do: "bg-gray-500"
  defp status_dot_class(_), do: "bg-gray-300"

  defp status_text_class(:ok), do: "text-green-600 dark:text-green-400"
  defp status_text_class(:redirect), do: "text-yellow-600 dark:text-yellow-400"
  defp status_text_class(:error), do: "text-red-600 dark:text-red-400"
  defp status_text_class(:not_found), do: "text-gray-600 dark:text-gray-400"
  defp status_text_class(_), do: "text-gray-400"

  defp status_color_class(:healthy), do: "text-green-600 dark:text-green-400"
  defp status_color_class(:mostly_healthy), do: "text-yellow-600 dark:text-yellow-400"
  defp status_color_class(:degraded), do: "text-orange-600 dark:text-orange-400"
  defp status_color_class(:critical), do: "text-red-600 dark:text-red-400"
  defp status_color_class(_), do: "text-gray-400"

  defp overall_status_text(:healthy), do: "✓ Healthy"
  defp overall_status_text(:mostly_healthy), do: "⚠ Mostly Healthy"
  defp overall_status_text(:degraded), do: "⚡ Degraded"
  defp overall_status_text(:critical), do: "✗ Critical"
  defp overall_status_text(_), do: "? Unknown"
end
