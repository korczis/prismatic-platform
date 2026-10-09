defmodule PrismaticWeb.KernelSystemLive do
  # TACH:EXEMPT - LiveView module, tested via Playwright E2E deep-crawl.spec.ts
  @moduledoc """
  System-level monitoring dashboard.

  Displays low-level system metrics including:
  - BEAM VM scheduler information
  - Port and atom usage statistics
  - Distributed Erlang metrics
  - I/O and garbage collection statistics

  No mock data - all metrics are sourced from actual system telemetry.
  Updates every 10 seconds for real-time monitoring.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.SystemProvider

  require Logger

  # 10 seconds
  @update_interval 10_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to periodic updates
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    socket =
      try do
        socket
        |> assign(:page_title, "System")
        |> assign(:loading, true)
        |> assign(:error, nil)
        |> load_system_data()
      rescue
        e ->
          Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")

          socket
          |> assign(:page_title, "System")
          |> assign(:loading, false)
          |> assign(:error, "Failed to load system metrics")
          |> assign(:metrics, nil)
      end

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    socket =
      try do
        load_system_data(socket)
      rescue
        e ->
          Logger.warning("#{__MODULE__} update_metrics failed: #{inspect(e)}")
          socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="system" page_title="System Metrics">
      <div class="space-y-6">
        <!-- Status Banner -->
        <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
          <div class="flex items-center justify-between">
            <div>
              <h2 class="text-lg font-semibold text-white">
                System Status
              </h2>
              <p class="mt-1 text-sm text-gray-400">
                Last updated: {if @metrics,
                  do: Calendar.strftime(@metrics.timestamp, "%H:%M:%S"),
                  else: "Never"}
              </p>
            </div>
            <div class="flex items-center">
              <div :if={@loading} class="flex items-center text-blue-400">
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
              <div :if={@error} class="flex items-center text-red-400">
                <.icon name="exclamation-triangle" class="w-5 h-5 mr-2" /> Error loading data
              </div>
              <div
                :if={@metrics && !@loading && !@error}
                class="flex items-center text-green-400"
              >
                <.icon name="check-circle" class="w-5 h-5 mr-2" /> System Monitoring Active
              </div>
            </div>
          </div>
        </div>
        
    <!-- Metrics Grid -->
        <div :if={@metrics} class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Scheduler Metrics -->
          <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              BEAM Schedulers
            </h3>
            <div class="space-y-4">
              <.metric_row
                label="Total Schedulers"
                value={@metrics.schedulers.total}
                icon="cpu-chip"
              />
              <.metric_row
                label="Online Schedulers"
                value={@metrics.schedulers.online}
                icon="bolt"
              />
              <.metric_row
                :if={@metrics.schedulers.utilization}
                label="Average Utilization"
                value={"#{Float.round(@metrics.schedulers.utilization * 100, 1)}%"}
                icon="chart-bar"
              />
              <div
                :if={!@metrics.schedulers.utilization}
                class="text-sm text-gray-400"
              >
                Utilization data not available
              </div>
            </div>
          </div>
          
    <!-- Resource Usage -->
          <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              Resource Usage
            </h3>
            <div class="space-y-4">
              <.metric_row
                label="Ports"
                value={"#{@metrics.ports.count} / #{@metrics.ports.limit} (#{@metrics.ports.usage_percentage}%)"}
                icon="plug"
              />
              <.metric_row
                label="Atoms"
                value={"#{PrismaticWeb.Helpers.NumberFormat.number_to_delimited(@metrics.atoms.count)} / #{PrismaticWeb.Helpers.NumberFormat.number_to_delimited(@metrics.atoms.limit)} (#{@metrics.atoms.usage_percentage}%)"}
                icon="tag"
              />
              <div class="mt-4">
                <.progress_bar
                  label="Port Usage"
                  percentage={@metrics.ports.usage_percentage}
                  color={usage_color(@metrics.ports.usage_percentage)}
                />
              </div>
              <div class="mt-2">
                <.progress_bar
                  label="Atom Usage"
                  percentage={@metrics.atoms.usage_percentage}
                  color={usage_color(@metrics.atoms.usage_percentage)}
                />
              </div>
            </div>
          </div>
          
    <!-- Distribution -->
          <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              Distributed Erlang
            </h3>
            <div class="space-y-4">
              <.metric_row
                label="Node Name"
                value={@metrics.distribution.node_name}
                icon="server"
              />
              <.metric_row
                label="Connected Nodes"
                value={@metrics.distribution.connected_nodes}
                icon="globe-alt"
              />
              <.metric_row
                label="Visibility"
                value={@metrics.distribution.visibility}
                icon="eye"
              />
              <.metric_row
                label="Cookie Set"
                value={if @metrics.distribution.cookie_set, do: "Yes", else: "No"}
                icon="key"
              />

              <div :if={@metrics.distribution.node_list != []} class="mt-4">
                <h4 class="text-sm font-medium text-white mb-2">
                  Connected Nodes
                </h4>
                <div class="space-y-1">
                  <div
                    :for={node <- @metrics.distribution.node_list}
                    class="text-sm text-gray-400 font-mono"
                  >
                    {node}
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- I/O and GC -->
          <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
            <h3 class="text-lg font-semibold text-white mb-4">
              I/O & Garbage Collection
            </h3>
            <div class="space-y-4">
              <div class="border-b border-white/5 pb-3">
                <h4 class="text-sm font-medium text-white mb-2">Input/Output</h4>
                <.metric_row
                  label="Input"
                  value={"#{@metrics.io.input_mb} MB"}
                  icon="arrow-down-tray"
                />
                <.metric_row
                  label="Output"
                  value={"#{@metrics.io.output_mb} MB"}
                  icon="arrow-up-tray"
                />
              </div>

              <div>
                <h4 class="text-sm font-medium text-white mb-2">
                  Garbage Collection
                </h4>
                <.metric_row
                  label="Collections"
                  value={PrismaticWeb.Helpers.NumberFormat.number_to_delimited(@metrics.gc.collections)}
                  icon="trash"
                />
                <.metric_row
                  label="Memory Reclaimed"
                  value={"#{@metrics.gc.mb_reclaimed} MB"}
                  icon="arrow-path"
                />
              </div>
            </div>
          </div>
        </div>
        
    <!-- No Data State -->
        <div :if={!@metrics && !@loading} class="text-center py-12">
          <.icon name="exclamation-triangle" class="w-16 h-16 text-gray-400 mx-auto mb-4" />
          <h3 class="text-lg font-semibold text-white mb-2">
            No System Data Available
          </h3>
          <p class="text-gray-400 mb-4">
            Unable to load system metrics. Check system telemetry configuration.
          </p>
          <button
            phx-click="reload_metrics"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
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
    {:noreply, load_system_data(socket)}
  end

  # Private functions

  defp load_system_data(socket) do
    case SystemProvider.get_system_metrics() do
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
        <span class="text-sm text-gray-400">{@label}</span>
      </div>
      <span class="text-sm font-medium text-white">{@value}</span>
    </div>
    """
  end

  defp progress_bar(assigns) do
    ~H"""
    <div class="w-full">
      <div class="flex items-center justify-between mb-1">
        <span class="text-xs text-gray-400">{@label}</span>
        <span class="text-xs text-gray-400">{@percentage}%</span>
      </div>
      <div class="w-full bg-white/10 rounded-full h-2 bg-white/5">
        <div class={"h-2 rounded-full #{@color}"} style={"width: #{@percentage}%"}></div>
      </div>
    </div>
    """
  end

  defp usage_color(percentage) when percentage < 50, do: "bg-green-500"
  defp usage_color(percentage) when percentage < 80, do: "bg-yellow-500"
  defp usage_color(_), do: "bg-red-500"
end
