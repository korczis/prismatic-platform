defmodule PrismaticWeb.KernelBlackboardLive do
  @moduledoc """
  Kernel Blackboard dashboard with real data from the Prismatic Blackboard system.

  Displays live blackboard metrics including:
  - Message counts and statistics
  - Recent entries and activity
  - Namespace breakdown
  - Search and filtering capabilities

  No mock data - all metrics sourced from actual blackboard ETS tables.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.BlackboardProvider
  alias PrismaticWeb.Security.NamespaceValidator

  require Logger

  # ARCHER SUPREME SECURITY: Import namespace validator for secure blackboard filtering

  # 10 seconds
  @update_interval 10_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Blackboard")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:search_query, "")
      |> assign(:namespace_filter, nil)
      |> load_blackboard_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_blackboard_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> search_entries()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_namespace", %{"namespace" => namespace}, socket) do
    # ARCHER SUPREME SECURITY: Validate namespace before atom conversion
    namespace_atom =
      if namespace == "" do
        nil
      else
        case NamespaceValidator.validate(namespace) do
          {:ok, valid_namespace} ->
            valid_namespace

          {:error, :invalid_namespace} ->
            Logger.warning("Security violation: Invalid namespace filter attempted",
              namespace: namespace,
              valid_namespaces: NamespaceValidator.valid_namespaces()
            )

            # Default to system namespace for graceful degradation
            :system
        end
      end

    socket =
      socket
      |> assign(:namespace_filter, namespace_atom)
      |> filter_entries()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:namespace_filter, nil)
      |> load_blackboard_data()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="blackboard" page_title="Blackboard">
      <div class="space-y-6">
        <!-- Status Summary -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              Blackboard Status
            </h2>
            <div :if={@loading} class="flex items-center text-blue-600 dark:text-blue-400">
              <svg
                class="animate-spin -ml-1 mr-3 h-5 w-5"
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
              Loading...
            </div>
          </div>

          <div :if={@metrics} class="grid grid-cols-1 md:grid-cols-4 gap-6">
            <div class="text-center">
              <div class="text-2xl font-bold text-gray-900 dark:text-white">
                {@metrics.message_count}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Messages</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-gray-900 dark:text-white">
                {@metrics.namespace_count}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Namespaces</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-gray-900 dark:text-white">
                {@metrics.memory_usage_mb} MB
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Memory</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-gray-900 dark:text-white">
                {if @metrics.last_activity, do: "Active", else: "Idle"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Status</div>
            </div>
          </div>
        </div>
        
    <!-- Search and Filters -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex flex-col sm:flex-row gap-4">
            <div class="flex-1">
              <label for="search" class="sr-only">Search entries</label>
              <div class="relative">
                <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
                  <.icon name="magnifying-glass" class="h-4 w-4 text-gray-400" />
                </div>
                <input
                  type="text"
                  name="search"
                  id="search"
                  class="block w-full pl-10 pr-3 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:placeholder-gray-400 focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                  placeholder="Search by key pattern (use * for wildcards)"
                  value={@search_query}
                  phx-change="search"
                />
              </div>
            </div>
            <div class="sm:w-48">
              <select
                name="namespace"
                class="block w-full pl-3 pr-10 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                phx-change="filter_namespace"
              >
                <option value="">All Namespaces</option>
                <option :for={ns <- get_available_namespaces(@namespace_stats)} value={ns}>
                  {ns}
                </option>
              </select>
            </div>
            <button
              type="button"
              phx-click="clear_filters"
              class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              Clear
            </button>
          </div>
        </div>
        
    <!-- Namespace Stats -->
        <div
          :if={@namespace_stats && map_size(@namespace_stats) > 0}
          class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Namespace Statistics
          </h3>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <div
              :for={{namespace, stats} <- @namespace_stats}
              class="border border-gray-200 dark:border-gray-600 rounded-lg p-4"
            >
              <div class="flex items-center justify-between mb-2">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {namespace}
                </span>
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  {Float.round(stats.memory_mb, 2)} MB
                </span>
              </div>
              <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                {stats.count}
              </div>
              <div class="text-xs text-gray-500 dark:text-gray-400">entries</div>
            </div>
          </div>
        </div>
        
    <!-- Recent Entries -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Recent Entries
              <span
                :if={@filtered_entries}
                class="text-sm font-normal text-gray-500 dark:text-gray-400"
              >
                ({length(@filtered_entries)} entries)
              </span>
            </h3>
          </div>

          <div :if={@filtered_entries && length(@filtered_entries) > 0} class="overflow-hidden">
            <div class="overflow-x-auto">
              <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-700">
                  <tr>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Namespace
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Key
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Value Preview
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Size
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Updated
                    </th>
                  </tr>
                </thead>
                <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                  <tr
                    :for={entry <- @filtered_entries}
                    class="hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                        {entry.namespace}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {entry.key}
                    </td>
                    <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400 max-w-xs truncate">
                      {format_value_preview(entry.value)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_bytes(entry.size_bytes)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_time_ago(entry.timestamp)}
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
          
    <!-- Empty State -->
          <div :if={!@filtered_entries || length(@filtered_entries) == 0} class="text-center py-12">
            <.icon name="clipboard-document-list" class="w-16 h-16 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              No Entries Found
            </h3>
            <p class="text-gray-600 dark:text-gray-400 mb-4">
              <%= if @search_query != "" || @namespace_filter do %>
                No entries match your current filters.
              <% else %>
                The blackboard is currently empty.
              <% end %>
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Data is sourced from the Prismatic Kernel Blackboard ETS table.
            </p>
          </div>
        </div>
      </div>
    </.kernel_layout>
    """
  end

  # Private functions

  defp load_blackboard_data(socket) do
    case BlackboardProvider.get_blackboard_metrics() do
      {:ok, metrics} ->
        namespace_stats = BlackboardProvider.get_namespace_stats()

        socket
        |> assign(:metrics, metrics)
        |> assign(:namespace_stats, namespace_stats)
        |> assign(:filtered_entries, metrics.recent_entries)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, error} ->
        socket
        |> assign(:metrics, nil)
        |> assign(:namespace_stats, %{})
        |> assign(:filtered_entries, [])
        |> assign(:loading, false)
        |> assign(:error, error)
    end
  end

  defp search_entries(socket) do
    if socket.assigns.search_query == "" do
      # Show recent entries
      entries =
        BlackboardProvider.get_recent_entries(
          namespace: socket.assigns.namespace_filter,
          limit: 50
        )

      assign(socket, :filtered_entries, entries)
    else
      entries = BlackboardProvider.search_entries(socket.assigns.search_query)
      assign(socket, :filtered_entries, entries)
    end
  end

  defp filter_entries(socket) do
    entries =
      BlackboardProvider.get_recent_entries(
        namespace: socket.assigns.namespace_filter,
        key_pattern: if(socket.assigns.search_query != "", do: socket.assigns.search_query),
        limit: 50
      )

    assign(socket, :filtered_entries, entries)
  end

  defp get_available_namespaces(namespace_stats) when is_map(namespace_stats) do
    namespace_stats
    |> Map.keys()
    |> Enum.sort()
  end

  defp get_available_namespaces(_), do: []

  defp format_value_preview(value) when is_map(value) do
    "[Map with #{map_size(value)} keys]"
  end

  defp format_value_preview(value) when is_list(value) do
    "[List with #{length(value)} items]"
  end

  defp format_value_preview(value) when is_binary(value) do
    if String.length(value) > 50 do
      String.slice(value, 0, 47) <> "..."
    else
      value
    end
  end

  defp format_value_preview(value), do: inspect(value, limit: 50)

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024), 1)} MB"

  defp format_time_ago(timestamp) do
    diff_seconds = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(timestamp)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end
end
