defmodule PrismaticWeb.KernelOverviewLive do
  @moduledoc """
  Kernel Overview dashboard with real telemetry data.

  Displays live system metrics including:
  - BEAM VM status (uptime, memory, processes)
  - ETS table statistics
  - Phoenix application health
  - Process utilization

  No mock data - all metrics are sourced from actual system telemetry.
  Updates every 5 seconds for real-time monitoring.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.OverviewProvider

  # 5 seconds
  @update_interval 5_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to periodic updates
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Kernel Overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_metrics()

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_metrics(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="overview" page_title="Kernel Overview">
      <div class="space-y-6">
        <!-- Status Banner -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                System Status
              </h2>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                Last updated: {if @metrics,
                  do: Calendar.strftime(@metrics.timestamp, "%H:%M:%S"),
                  else: "Never"}
              </p>
            </div>
            <div class="flex items-center">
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
              <div :if={@error} class="flex items-center text-red-600 dark:text-red-400">
                <.icon name="exclamation-triangle" class="w-5 h-5 mr-2" /> Error loading data
              </div>
              <div
                :if={@metrics && !@loading && !@error}
                class="flex items-center text-green-600 dark:text-green-400"
              >
                <.icon name="check-circle" class="w-5 h-5 mr-2" /> System Healthy
              </div>
            </div>
          </div>
        </div>
        
    <!-- Metrics Grid -->
        <div :if={@metrics} class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- VM Metrics -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              BEAM Virtual Machine
            </h3>
            <div class="space-y-4">
              <.metric_row
                label="Uptime"
                value={format_uptime(@metrics.vm.uptime_seconds)}
                icon="clock"
              />
              <.metric_row
                label="Memory Usage"
                value={"#{@metrics.vm.memory_mb} MB"}
                icon="cpu-chip"
              />
              <.metric_row
                label="Process Count"
                value={"#{@metrics.processes.count} / #{@metrics.processes.limit}"}
                icon="users"
              />
              <.metric_row
                label="CPU Cores"
                value={@metrics.vm.cpu_cores}
                icon="server"
              />
              <.metric_row
                label="Garbage Collections"
                value={Number.Delimit.number_to_delimited(@metrics.vm.garbage_collections)}
                icon="trash"
              />
            </div>
          </div>
          
    <!-- Memory Breakdown -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Memory Breakdown
            </h3>
            <div class="space-y-4">
              <.metric_row
                label="Processes"
                value={"#{@metrics.vm.memory_processes_mb} MB"}
                icon="cog-6-tooth"
              />
              <.metric_row
                label="System"
                value={"#{@metrics.vm.memory_system_mb} MB"}
                icon="server"
              />
              <.metric_row
                label="Atoms"
                value={"#{@metrics.vm.memory_atoms_mb} MB"}
                icon="tag"
              />
              <.metric_row
                label="ETS Tables"
                value={"#{@metrics.ets.memory_mb} MB (#{@metrics.ets.table_count} tables)"}
                icon="table-cells"
              />
            </div>
          </div>
          
    <!-- Application Status -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Application Status
            </h3>
            <div class="space-y-4">
              <.status_row
                label="Phoenix Endpoint"
                status={@metrics.phoenix.endpoint_status}
              />
              <.status_row
                label="PubSub"
                status={@metrics.phoenix.pubsub_status}
              />
              <.status_row
                label="Application"
                status={@metrics.phoenix.application_status}
              />
            </div>

            <div class="mt-6">
              <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">
                Loaded Applications
              </h4>
              <div class="space-y-2">
                <div
                  :for={app <- @metrics.phoenix.applications}
                  class="flex items-center justify-between text-sm"
                >
                  <span class="text-gray-600 dark:text-gray-400">{app.name}</span>
                  <.kernel_status_badge status={app.status} />
                </div>
              </div>
            </div>
          </div>
          
    <!-- ETS Tables -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              ETS Tables (Top 5)
            </h3>
            <div class="space-y-3">
              <div
                :for={table <- Enum.take(@metrics.ets.tables, 5)}
                class="flex items-center justify-between"
              >
                <div class="flex-1">
                  <div class="text-sm font-medium text-gray-900 dark:text-white">
                    {inspect(table.name)}
                  </div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    {table.size} entries • {table.type}
                  </div>
                </div>
                <div class="text-sm text-gray-600 dark:text-gray-400">
                  {Float.round(table.memory_bytes / 1_048_576, 1)} MB
                </div>
              </div>
            </div>

            <div :if={length(@metrics.ets.tables) == 0} class="text-center py-8">
              <.icon name="table-cells" class="w-12 h-12 text-gray-400 mx-auto mb-2" />
              <p class="text-gray-500 dark:text-gray-400">No ETS tables found</p>
            </div>
          </div>
        </div>
        
    <!-- No Data State -->
        <div :if={!@metrics && !@loading} class="text-center py-12">
          <.icon name="exclamation-triangle" class="w-16 h-16 text-gray-400 mx-auto mb-4" />
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            No Data Available
          </h3>
          <p class="text-gray-600 dark:text-gray-400 mb-4">
            Unable to load system metrics. Check telemetry configuration.
          </p>
          <button
            phx-click="reload_metrics"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <.icon name="arrow-path" class="w-4 h-4 mr-2" /> Retry
          </button>
        </div>
      </div>
    </.kernel_layout>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_metrics", _params, socket) do
    {:noreply, load_metrics(socket)}
  end

  # Private functions

  defp load_metrics(socket) do
    case OverviewProvider.get_overview_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, error} ->
        socket
        |> assign(:metrics, nil)
        |> assign(:loading, false)
        |> assign(:error, error)
    end
  end

  defp metric_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between">
      <div class="flex items-center">
        <.icon name={@icon} class="w-4 h-4 text-gray-400 mr-2" />
        <span class="text-sm text-gray-600 dark:text-gray-400">{@label}</span>
      </div>
      <span class="text-sm font-medium text-gray-900 dark:text-white">{@value}</span>
    </div>
    """
  end

  defp status_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between">
      <span class="text-sm text-gray-600 dark:text-gray-400">{@label}</span>
      <.kernel_status_badge status={@status} />
    </div>
    """
  end

  defp kernel_status_badge(assigns) do
    {color_class, text} =
      case assigns.status do
        :ok -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "OK"}
        :started -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Started"}
        :loaded -> {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Loaded"}
        :stopped -> {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Stopped"}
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

  defp format_uptime(seconds) when is_integer(seconds) do
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    minutes = div(rem(seconds, 3600), 60)
    remaining_seconds = rem(seconds, 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m"
      hours > 0 -> "#{hours}h #{minutes}m #{remaining_seconds}s"
      minutes > 0 -> "#{minutes}m #{remaining_seconds}s"
      true -> "#{remaining_seconds}s"
    end
  end

  defp format_uptime(_), do: "Unknown"
end
