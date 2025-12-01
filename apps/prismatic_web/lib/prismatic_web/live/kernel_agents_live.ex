defmodule PrismaticWeb.KernelAgentsLive do
  @moduledoc """
  Kernel Agents dashboard with real data from the Prismatic Agents Registry.

  Displays live agent metrics including:
  - Agent status (online/offline/error)
  - Health status and response times
  - Registry statistics and memory usage
  - Heartbeat monitoring and last seen
  - Agent capabilities and configurations

  No mock data - all metrics sourced from actual agent processes and registry.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.AgentsProvider
  alias PrismaticWeb.Security.AgentStatusValidator
  alias PrismaticWeb.Security.HealthStatusValidator

  require Logger

  # 15 seconds
  @update_interval 15_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Agents")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:status_filter, nil)
      |> assign(:health_filter, nil)
      |> load_agent_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_agent_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    # ARCHER SUPREME SECURITY: Validate agent status before atom conversion
    status_atom =
      if status == "" do
        nil
      else
        case AgentStatusValidator.validate(status) do
          {:ok, valid_status} ->
            valid_status

          {:error, :invalid_agent_status} ->
            Logger.warning("Security violation: Invalid agent status filter attempted",
              status: status,
              valid_statuses: AgentStatusValidator.valid_types()
            )

            nil
        end
      end

    socket =
      socket
      |> assign(:status_filter, status_atom)
      |> filter_agents()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_health", %{"health" => health}, socket) do
    # ARCHER SUPREME SECURITY: Validate health status before atom conversion
    health_atom =
      if health == "" do
        nil
      else
        case HealthStatusValidator.validate(health) do
          {:ok, valid_health} ->
            valid_health

          {:error, :invalid_health_status} ->
            Logger.warning("Security violation: Invalid health status filter attempted",
              health: health,
              valid_statuses: HealthStatusValidator.valid_types()
            )

            nil
        end
      end

    socket =
      socket
      |> assign(:health_filter, health_atom)
      |> filter_agents()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:status_filter, nil)
      |> assign(:health_filter, nil)
      |> load_agent_data()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_agent", %{"_agent_id" => _agent_id}, socket) do
    # For now, just refresh all data
    # In a real implementation, this could refresh just one agent
    {:noreply, load_agent_data(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="agents" page_title="Agents">
      <div class="space-y-6">
        <!-- Status Summary -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              Agent Registry Status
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
                {@metrics.total_agents}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Total Agents</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                {@metrics.online_agents}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Online</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
                {@metrics.offline_agents}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Offline</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-red-600 dark:text-red-400">
                {@metrics.error_agents}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Error</div>
            </div>
          </div>

          <div :if={@metrics} class="mt-6 grid grid-cols-1 md:grid-cols-3 gap-6">
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @metrics.average_response_time,
                  do: "#{@metrics.average_response_time}ms",
                  else: "N/A"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Avg Response Time</div>
            </div>
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {@metrics.registry_memory_mb} MB
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Registry Memory</div>
            </div>
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @metrics.last_heartbeat,
                  do: format_time_ago(@metrics.last_heartbeat),
                  else: "None"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Last Heartbeat</div>
            </div>
          </div>
        </div>
        
    <!-- Filters -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex flex-col sm:flex-row gap-4">
            <div class="sm:w-48">
              <label
                for="status-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Status Filter
              </label>
              <select
                id="status-filter"
                name="status"
                class="block w-full pl-3 pr-10 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                phx-change="filter_status"
              >
                <option value="">All Status</option>
                <option value="online" selected={@status_filter == :online}>Online</option>
                <option value="offline" selected={@status_filter == :offline}>Offline</option>
                <option value="error" selected={@status_filter == :error}>Error</option>
              </select>
            </div>
            <div class="sm:w-48">
              <label
                for="health-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Health Filter
              </label>
              <select
                id="health-filter"
                name="health"
                class="block w-full pl-3 pr-10 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                phx-change="filter_health"
              >
                <option value="">All Health</option>
                <option value="healthy" selected={@health_filter == :healthy}>Healthy</option>
                <option value="degraded" selected={@health_filter == :degraded}>Degraded</option>
                <option value="unhealthy" selected={@health_filter == :unhealthy}>Unhealthy</option>
              </select>
            </div>
            <div class="flex items-end">
              <button
                type="button"
                phx-click="clear_filters"
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                Clear Filters
              </button>
            </div>
          </div>
        </div>
        
    <!-- Agents Table -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Agent Registry
              <span
                :if={@filtered_agents}
                class="text-sm font-normal text-gray-500 dark:text-gray-400"
              >
                ({length(@filtered_agents)} agents)
              </span>
            </h3>
          </div>

          <div :if={@filtered_agents && length(@filtered_agents) > 0} class="overflow-hidden">
            <div class="overflow-x-auto">
              <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-700">
                  <tr>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Agent
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Status
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Health
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Response Time
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Memory
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Last Seen
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Capabilities
                    </th>
                  </tr>
                </thead>
                <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                  <tr :for={agent <- @filtered_agents} class="hover:bg-gray-50 dark:hover:bg-gray-700">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="flex items-center">
                        <div>
                          <div class="text-sm font-medium text-gray-900 dark:text-white">
                            {agent.agent_id}
                          </div>
                          <div class="text-sm text-gray-500 dark:text-gray-400">
                            {inspect(agent.module)}
                          </div>
                        </div>
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.agent_status_badge status={agent.status} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.health_badge health={agent.health_status} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {if agent.response_time_ms, do: "#{agent.response_time_ms}ms", else: "N/A"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {if agent.memory_mb, do: "#{agent.memory_mb} MB", else: "N/A"}
                      <div
                        :if={agent.message_queue_len && agent.message_queue_len > 0}
                        class="text-xs text-gray-500"
                      >
                        Queue: {agent.message_queue_len}
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {if agent.last_seen, do: format_time_ago(agent.last_seen), else: "Never"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="flex flex-wrap gap-1">
                        <span
                          :for={capability <- agent.capabilities}
                          class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                        >
                          {capability}
                        </span>
                      </div>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
          
    <!-- Empty State -->
          <div :if={!@filtered_agents || length(@filtered_agents) == 0} class="text-center py-12">
            <.icon name="users" class="w-16 h-16 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              No Agents Found
            </h3>
            <p class="text-gray-600 dark:text-gray-400 mb-4">
              <%= if @status_filter || @health_filter do %>
                No agents match your current filters.
              <% else %>
                No agents are currently registered in the system.
              <% end %>
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Data is sourced from the Prismatic Agents Registry.
            </p>
          </div>
        </div>
      </div>
    </.kernel_layout>
    """
  end

  # Private functions

  defp load_agent_data(socket) do
    case AgentsProvider.get_agent_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:filtered_agents, metrics.agents)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, error} ->
        socket
        |> assign(:metrics, nil)
        |> assign(:filtered_agents, [])
        |> assign(:loading, false)
        |> assign(:error, error)
    end
  end

  defp filter_agents(socket) do
    if socket.assigns.metrics do
      agents =
        socket.assigns.metrics.agents
        |> filter_by_status(socket.assigns.status_filter)
        |> filter_by_health(socket.assigns.health_filter)

      assign(socket, :filtered_agents, agents)
    else
      socket
    end
  end

  defp filter_by_status(agents, nil), do: agents

  defp filter_by_status(agents, status) do
    Enum.filter(agents, &(&1.status == status))
  end

  defp filter_by_health(agents, nil), do: agents

  defp filter_by_health(agents, health) do
    Enum.filter(agents, &(&1.health_status == health))
  end

  defp agent_status_badge(assigns) do
    {color_class, text} =
      case assigns.status do
        :online -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Online"}
        :offline -> {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Offline"}
        :error -> {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Error"}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      {@text}
    </span>
    """
  end

  defp health_badge(assigns) do
    {color_class, text, icon} =
      case assigns.health do
        :healthy ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Healthy", "check-circle"}

        :degraded ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Degraded", "exclamation-triangle"}

        :unhealthy ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Unhealthy", "x-circle"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown", "question-mark-circle"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)
    assigns = assign(assigns, :icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      <.icon name={@icon} class="w-3 h-3 mr-1" />
      {@text}
    </span>
    """
  end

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
