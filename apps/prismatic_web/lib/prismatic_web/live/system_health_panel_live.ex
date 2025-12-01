defmodule PrismaticWeb.SystemHealthPanelLive do
  @moduledoc """
  Real-time System Health Monitoring Dashboard.

  Displays live system metrics with Chart.js visualizations:
  - CPU usage and load average
  - Memory allocation and garbage collection
  - Storage capacity and I/O metrics
  - System uptime and BEAM VM statistics

  Created: 2025-10-04T21:23:18.908784Z
  Updated: 2025-10-04 (Feature-a-day implementation)
  """
  use PrismaticWeb, :live_view

  @update_interval 2_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:health")

      # Schedule periodic updates
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "System Health Panel")
     |> assign(:loading, false)
     |> assign_initial_metrics()}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    socket = assign_current_metrics(socket)

    # Push chart updates to JavaScript hooks
    push_event(socket, "update_system_chart", %{
      cpu_usage: socket.assigns.metrics.cpu.utilization,
      memory_usage: socket.assigns.metrics.memory.used_percent,
      storage_usage: socket.assigns.metrics.storage.used_percent,
      timestamp: DateTime.to_unix(socket.assigns.metrics.timestamp, :millisecond)
    })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:system_health_update, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> assign(:loading, true)
     |> assign_current_metrics()
     |> assign(:loading, false)}
  end

  defp assign_initial_metrics(socket) do
    socket
    |> assign(:metrics, get_system_metrics())
    |> assign(:history, [])
  end

  defp assign_current_metrics(socket) do
    metrics = get_system_metrics()

    socket
    |> assign(:metrics, metrics)
    |> update(:history, fn history ->
      # Keep last 30 data points for charts
      Enum.take([metrics | history], 30)
    end)
  end

  defp get_system_metrics do
    %{
      cpu: get_cpu_metrics(),
      memory: get_memory_metrics(),
      storage: get_storage_metrics(),
      system: get_system_info(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp get_cpu_metrics do
    # :cpu_sup returns plain values on macOS, tuples on Linux
    cpu_count = :cpu_sup.nprocs()
    cpu_util = :cpu_sup.util()
    load_avg = :cpu_sup.avg1() / 256

    %{
      count: cpu_count,
      utilization: round(cpu_util),
      load_average: Float.round(load_avg, 2),
      status: cpu_status(cpu_util)
    }
  end

  defp get_memory_metrics do
    mem_data = :memsup.get_system_memory_data()
    total_mem = Keyword.get(mem_data, :total_memory, 0)
    free_mem = Keyword.get(mem_data, :free_memory, 0)
    used_mem = total_mem - free_mem
    used_percent = if total_mem > 0, do: round(used_mem / total_mem * 100), else: 0

    %{
      total: format_bytes(total_mem),
      used: format_bytes(used_mem),
      free: format_bytes(free_mem),
      used_percent: used_percent,
      status: memory_status(used_percent)
    }
  end

  defp get_storage_metrics do
    disk_data = :disksup.get_disk_data()

    # Get root partition or first available
    {_mount, total_kb, percent_used} =
      case disk_data do
        [{mount, total, percent} | _] -> {mount, total, percent}
        [] -> {"/", 0, 0}
      end

    used_kb = round(total_kb * percent_used / 100)
    free_kb = total_kb - used_kb

    %{
      total: format_bytes(total_kb * 1024),
      used: format_bytes(used_kb * 1024),
      free: format_bytes(free_kb * 1024),
      used_percent: percent_used,
      status: storage_status(percent_used)
    }
  end

  defp get_system_info do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_seconds = div(uptime_ms, 1000)

    %{
      uptime: format_uptime(uptime_seconds),
      otp_release: System.otp_release(),
      elixir_version: System.version(),
      schedulers: System.schedulers_online(),
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count)
    }
  end

  defp cpu_status(util) when util < 60, do: :healthy
  defp cpu_status(util) when util < 80, do: :warning
  defp cpu_status(_), do: :critical

  defp memory_status(percent) when percent < 70, do: :healthy
  defp memory_status(percent) when percent < 85, do: :warning
  defp memory_status(_), do: :critical

  defp storage_status(percent) when percent < 75, do: :healthy
  defp storage_status(percent) when percent < 90, do: :warning
  defp storage_status(_), do: :critical

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes) when bytes < 1_073_741_824, do: "#{Float.round(bytes / 1_048_576, 1)} MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 2)} GB"

  defp format_uptime(seconds) do
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    minutes = div(rem(seconds, 3600), 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m"
      hours > 0 -> "#{hours}h #{minutes}m"
      true -> "#{minutes}m"
    end
  end

  defp status_color(:healthy), do: "text-green-600 bg-green-100"
  defp status_color(:warning), do: "text-yellow-600 bg-yellow-100"
  defp status_color(:critical), do: "text-red-600 bg-red-100"

  defp status_icon(:healthy), do: "✓"
  defp status_icon(:warning), do: "⚠"
  defp status_icon(:critical), do: "✗"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            System Health Panel
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Real-time system monitoring and telemetry
          </p>
        </div>

        <button
          phx-click="refresh"
          class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
          disabled={@loading}
        >
          <%= if @loading do %>
            Refreshing...
          <% else %>
            Refresh
          <% end %>
        </button>
      </div>
      
    <!-- Health Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-6">
        <!-- CPU Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">CPU</h3>
            <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_color(@metrics.cpu.status)}"}>
              {status_icon(@metrics.cpu.status)} {@metrics.cpu.status}
            </span>
          </div>

          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Utilization:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {@metrics.cpu.utilization}%
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Load Average:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {@metrics.cpu.load_average}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Cores:</span>
              <span class="font-semibold text-gray-900 dark:text-white">{@metrics.cpu.count}</span>
            </div>
          </div>
        </div>
        
    <!-- Memory Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Memory</h3>
            <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_color(@metrics.memory.status)}"}>
              {status_icon(@metrics.memory.status)} {@metrics.memory.status}
            </span>
          </div>

          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Used:</span>
              <span class="font-semibold text-gray-900 dark:text-white">{@metrics.memory.used}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Free:</span>
              <span class="font-semibold text-gray-900 dark:text-white">{@metrics.memory.free}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Utilization:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {@metrics.memory.used_percent}%
              </span>
            </div>
          </div>
        </div>
        
    <!-- Storage Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Storage</h3>
            <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_color(@metrics.storage.status)}"}>
              {status_icon(@metrics.storage.status)} {@metrics.storage.status}
            </span>
          </div>

          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Used:</span>
              <span class="font-semibold text-gray-900 dark:text-white">{@metrics.storage.used}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Free:</span>
              <span class="font-semibold text-gray-900 dark:text-white">{@metrics.storage.free}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Utilization:</span>
              <span class="font-semibold text-gray-900 dark:text-white">
                {@metrics.storage.used_percent}%
              </span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Trending Charts -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
        <!-- CPU Trend Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6" data-system-type="cpu">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            CPU Utilization Trend
          </h3>
          <div class="h-64">
            <canvas
              id="cpu-trend-chart"
              phx-hook="SystemChart"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Memory Trend Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6" data-system-type="memory">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Memory Usage Trend</h3>
          <div class="h-64">
            <canvas
              id="memory-trend-chart"
              phx-hook="SystemChart"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Storage Trend Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6" data-system-type="storage">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Storage Capacity Trend
          </h3>
          <div class="h-64">
            <canvas
              id="storage-trend-chart"
              phx-hook="SystemChart"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
      </div>
      
    <!-- System Information -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">System Information</h3>

        <div class="grid grid-cols-2 md:grid-cols-3 gap-4">
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">Uptime</span>
            <p class="font-semibold text-gray-900 dark:text-white">{@metrics.system.uptime}</p>
          </div>
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">Elixir Version</span>
            <p class="font-semibold text-gray-900 dark:text-white">
              {@metrics.system.elixir_version}
            </p>
          </div>
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">OTP Release</span>
            <p class="font-semibold text-gray-900 dark:text-white">{@metrics.system.otp_release}</p>
          </div>
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">Schedulers</span>
            <p class="font-semibold text-gray-900 dark:text-white">{@metrics.system.schedulers}</p>
          </div>
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">Processes</span>
            <p class="font-semibold text-gray-900 dark:text-white">{@metrics.system.process_count}</p>
          </div>
          <div>
            <span class="text-sm text-gray-600 dark:text-gray-400">Ports</span>
            <p class="font-semibold text-gray-900 dark:text-white">{@metrics.system.port_count}</p>
          </div>
        </div>
      </div>
      
    <!-- Footer -->
      <div class="mt-6 text-center text-sm text-gray-500 dark:text-gray-400">
        Last updated: {DateTime.to_string(@metrics.timestamp)} • Auto-refresh every 2 seconds
      </div>
    </div>
    """
  end
end
