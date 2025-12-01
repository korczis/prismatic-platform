defmodule PrismaticWeb.Mcp.RunsLive do
  @moduledoc """
  MCP Execution History Dashboard.

  Provides comprehensive interface for MCP tool execution history:
  - Execution history with results
  - Filter by status (success, error, pending)
  - Filter by tool and time range
  - Detailed execution logs
  - Re-run capability
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to MCP execution events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:executions")

      # Schedule periodic refresh
      :timer.send_interval(10_000, self(), :refresh_runs)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Execution History")
      |> assign(:filter_status, "all")
      |> assign(:filter_tool, "all")
      |> assign(:search, "")
      |> load_runs()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    filter_status = Map.get(params, "status", "all")
    filter_tool = Map.get(params, "tool", "all")
    search = Map.get(params, "search", "")

    socket =
      socket
      |> assign(:filter_status, filter_status)
      |> assign(:filter_tool, filter_tool)
      |> assign(:search, search)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/runs?status=#{status}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => search}, socket) do
    {:noreply,
     socket
     |> assign(:search, search)
     |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_details", %{"run_id" => run_id}, socket) do
    Logger.info("View execution details: #{run_id}")

    {:noreply, put_flash(socket, :info, "Execution details: #{run_id}")}
  end

  @impl true
  def handle_info(:refresh_runs, socket) do
    {:noreply, load_runs(socket)}
  end

  @impl true
  def handle_info({:execution_completed, _event}, socket) do
    {:noreply, load_runs(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">MCP Execution History</h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Tool execution history and results
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
            {length(@runs)} executions
          </span>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="flex flex-col sm:flex-row gap-4">
        <!-- Status Filter -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Filter by Status
          </label>
          <select
            phx-change="filter_status"
            name="status"
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Statuses</option>
            <option value="success">Success</option>
            <option value="error">Error</option>
            <option value="pending">Pending</option>
          </select>
        </div>
        
    <!-- Search -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Search Executions
          </label>
          <input
            type="text"
            phx-change="search"
            phx-debounce="300"
            name="search"
            value={@search}
            placeholder="Search by tool name or execution ID..."
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          />
        </div>
      </div>
      
    <!-- Execution History Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
        <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
          <thead class="bg-gray-50 dark:bg-gray-700">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Execution ID
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Tool
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Status
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Timestamp
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Duration
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                Actions
              </th>
            </tr>
          </thead>
          <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
            <%= for run <- @filtered_runs do %>
              <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-gray-100">
                  {run.id}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {run.tool}
                </td>
                <td class="px-6 py-4 whitespace-nowrap">
                  {render_status_badge(run.status)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {format_timestamp(run.timestamp)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                  {run.duration}ms
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm">
                  <button
                    phx-click="view_details"
                    phx-value-run_id={run.id}
                    class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300"
                  >
                    View Details
                  </button>
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>

      <%= if Enum.empty?(@filtered_runs) do %>
        <div class="text-center py-12">
          <p class="text-gray-500 dark:text-gray-400">No execution history found</p>
        </div>
      <% end %>
    </div>
    """
  end

  ## Private Functions

  defp load_runs(socket) do
    # Mock execution history - in production this would query the database
    runs = [
      %{
        id: "exec_abc123",
        tool: "blackboard.get",
        status: :success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
        duration: 45
      },
      %{
        id: "exec_def456",
        tool: "blackboard.put",
        status: :success,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-1800, :second),
        duration: 32
      },
      %{
        id: "exec_ghi789",
        tool: "blackboard.query",
        status: :error,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-900, :second),
        duration: 120
      }
    ]

    socket
    |> assign(:runs, runs)
    |> apply_filters()
  end

  defp apply_filters(socket) do
    runs = socket.assigns.runs
    filter_status = socket.assigns.filter_status
    search = socket.assigns.search

    filtered_runs =
      runs
      |> filter_by_status(filter_status)
      |> filter_by_search(search)

    assign(socket, :filtered_runs, filtered_runs)
  end

  defp filter_by_status(runs, "all"), do: runs

  defp filter_by_status(runs, status) do
    status_atom = String.to_existing_atom(status)
    Enum.filter(runs, fn run -> run.status == status_atom end)
  end

  defp filter_by_search(runs, ""), do: runs

  defp filter_by_search(runs, search) do
    search_lower = String.downcase(search)

    Enum.filter(runs, fn run ->
      String.contains?(String.downcase(run.tool), search_lower) ||
        String.contains?(String.downcase(run.id), search_lower)
    end)
  end

  defp render_status_badge(status) do
    {badge_class, status_text} =
      case status do
        :success ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", "Success"}

        :error ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200", "Error"}

        :pending ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", "Pending"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200", "Unknown"}
      end

    Phoenix.HTML.raw("""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{badge_class}">
      #{status_text}
    </span>
    """)
  end

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end
end
