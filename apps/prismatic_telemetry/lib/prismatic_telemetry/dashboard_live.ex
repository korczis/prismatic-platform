defmodule PrismaticTelemetry.DashboardLive do
  @moduledoc """
  Real-time telemetry dashboard showing system metrics and health.

  Displays live telemetry data including:
  - System health and performance metrics
  - Event rates and error counts
  - Memory and process statistics
  - Active telemetry handlers
  """

  use Phoenix.LiveView

  @refresh_interval 5_000

  # ============================================================================
  # LiveView Callbacks
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry events
      :telemetry.attach(
        :dashboard_metrics,
        [:prismatic],
        &handle_telemetry/4,
        self()
      )

      # Schedule periodic refresh
      Process.send_after(self(), :refresh, @refresh_interval)
    end

    {:ok,
     socket
     |> assign(:metrics, %{})
     |> assign(:events, [])
     |> assign(:stats, get_system_stats())
     |> assign(:handlers, PrismaticTelemetry.handlers())}
  end

  @impl true
  def terminate(_reason, _socket) do
    :telemetry.detach(:dashboard_metrics)
    :ok
  end

  @impl true
  def handle_info(:refresh, socket) do
    Process.send_after(self(), :refresh, @refresh_interval)

    {:noreply,
     socket
     |> assign(:stats, get_system_stats())
     |> assign(:handlers, PrismaticTelemetry.handlers())}
  end

  def handle_info({:telemetry_event, event, measurements, metadata}, socket) do
    new_event = %{
      name: Enum.join(event, "."),
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    events = [new_event | socket.assigns.events] |> Enum.take(100)

    # Update metrics
    metrics = update_metrics(socket.assigns.metrics, event, measurements)

    {:noreply,
     socket
     |> assign(:events, events)
     |> assign(:metrics, metrics)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
      <div class="py-6">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Telemetry Dashboard
          </h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Real-time system metrics and telemetry events
          </p>
        </div>

        <!-- System Stats Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Health Status</h3>
            <div class="mt-2 flex items-center">
              <%= case PrismaticTelemetry.health() do %>
                <% :healthy -> %>
                  <div class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                    <div class="w-1.5 h-1.5 bg-green-400 rounded-full mr-1.5"></div>
                    Healthy
                  </div>
                <% :unhealthy -> %>
                  <div class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
                    <div class="w-1.5 h-1.5 bg-red-400 rounded-full mr-1.5"></div>
                    Unhealthy
                  </div>
              <% end %>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Uptime</h3>
            <div class="mt-2 text-2xl font-bold text-gray-900 dark:text-white">
              <%= format_duration(@stats.uptime_ms) %>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Processes</h3>
            <div class="mt-2 text-2xl font-bold text-gray-900 dark:text-white">
              <%= @stats.process_count %>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Memory Usage</h3>
            <div class="mt-2 text-2xl font-bold text-gray-900 dark:text-white">
              <%= format_memory(@stats.memory.total) %>
            </div>
          </div>
        </div>

        <!-- Metrics Overview -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
          <!-- Event Metrics -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">Event Metrics</h3>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <%= for {event_type, count} <- @metrics do %>
                  <div class="flex justify-between items-center">
                    <span class="text-sm text-gray-600 dark:text-gray-400"><%= event_type %></span>
                    <span class="font-mono text-sm font-medium text-gray-900 dark:text-white"><%= count %></span>
                  </div>
                <% end %>
              </div>
            </div>
          </div>

          <!-- Active Handlers -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Active Handlers
                <span class="ml-2 inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                  <%= length(@handlers) %>
                </span>
              </h3>
            </div>
            <div class="p-6">
              <div class="space-y-3">
                <%= for handler <- @handlers do %>
                  <div class="flex flex-col">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      <%= handler.id %>
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      <%= Enum.join(handler.event, ".") %>
                    </div>
                    <div class="text-xs text-blue-600 dark:text-blue-400">
                      <%= handler.module %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>

        <!-- Recent Events -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white">Recent Events</h3>
          </div>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Timestamp
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Event
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Measurements
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                    Metadata
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for event <- Enum.take(@events, 50) do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-xs font-mono text-gray-900 dark:text-gray-300">
                      <%= event.timestamp |> DateTime.to_time() |> Time.to_string() %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                        <%= event.name %>
                      </span>
                    </td>
                    <td class="px-6 py-4 text-xs text-gray-600 dark:text-gray-400">
                      <%= Jason.encode!(event.measurements) %>
                    </td>
                    <td class="px-6 py-4 text-xs text-gray-600 dark:text-gray-400 max-w-xs truncate">
                      <%= Jason.encode!(event.metadata) %>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp handle_telemetry(event, measurements, metadata, pid) do
    send(pid, {:telemetry_event, event, measurements, metadata})
  end

  defp get_system_stats do
    PrismaticTelemetry.stats()
  end

  defp update_metrics(metrics, event, _measurements) do
    event_name = Enum.join(event, ".")
    Map.update(metrics, event_name, 1, &(&1 + 1))
  end

  defp format_duration(ms) when is_integer(ms) do
    cond do
      ms < 60_000 -> "#{div(ms, 1000)}s"
      ms < 3_600_000 -> "#{div(ms, 60_000)}m"
      ms < 86_400_000 -> "#{div(ms, 3_600_000)}h"
      true -> "#{div(ms, 86_400_000)}d"
    end
  end

  defp format_memory(bytes) when is_integer(bytes) do
    cond do
      bytes < 1024 -> "#{bytes}B"
      bytes < 1_048_576 -> "#{div(bytes, 1024)}KB"
      bytes < 1_073_741_824 -> "#{div(bytes, 1_048_576)}MB"
      true -> "#{div(bytes, 1_073_741_824)}GB"
    end
  end
end
