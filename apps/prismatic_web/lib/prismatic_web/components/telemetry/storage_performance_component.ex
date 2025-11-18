defmodule PrismaticWeb.Components.Telemetry.StoragePerformanceComponent do
  @moduledoc """
  Mycelial Component: Storage Performance Metrics

  ## Mycelial Architecture Pattern

  This component represents a **performance monitoring node** in the telemetry network:

  - **Input Hyphae**: Receives storage_performance from parent
  - **Processing**: Calculates and displays latency percentiles
  - **Output**: Performance cards and operation breakdown table
  - **Adaptation**: Handles empty state gracefully

  ## Nutrient Structure

  The storage_performance map contains:
  - `operations_per_second`: Float - throughput metric
  - `avg_latency_ms`: Float - mean latency
  - `p95_latency_ms`: Float - 95th percentile
  - `p99_latency_ms`: Float - 99th percentile
  - `by_operation`: Map of operation-specific stats

  ## Usage

      <.storage_performance storage_performance={@storage_performance} />

  """
  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  attr :storage_performance, :map, required: true, doc: "Storage performance metrics"

  @spec storage_performance(term()) :: term()
  def storage_performance(assigns) do
    ~H"""
    <div class="mb-6">
      <h2 class="text-2xl font-semibold text-gray-900 dark:text-white mb-4">
        Storage Performance
      </h2>

      <%= if map_size(@storage_performance) == 0 do %>
        <.empty_state message="No storage operations recorded yet" />
      <% else %>
        <!-- Performance Cards Grid -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-4">
          <.performance_card
            title="Ops/Second"
            value={Float.round(@storage_performance.operations_per_second, 2)}
            unit=""
            icon="hero-bolt"
            icon_color="text-blue-500"
          />

          <.performance_card
            title="Avg Latency"
            value={Float.round(@storage_performance.avg_latency_ms, 2)}
            unit="ms"
            icon="hero-clock"
            icon_color="text-green-500"
          />

          <.performance_card
            title="P95 Latency"
            value={Float.round(@storage_performance.p95_latency_ms, 2)}
            unit="ms"
            icon="hero-chart-bar"
            icon_color="text-yellow-500"
          />

          <.performance_card
            title="P99 Latency"
            value={Float.round(@storage_performance.p99_latency_ms, 2)}
            unit="ms"
            icon="hero-chart-bar-square"
            icon_color="text-red-500"
          />
        </div>
        
    <!-- Operations Breakdown Table -->
        <.operations_table operations={@storage_performance.by_operation} />
      <% end %>
    </div>
    """
  end

  # Private Components

  attr :title, :string, required: true
  attr :value, :float, required: true
  attr :unit, :string, default: ""
  attr :icon, :string, required: true
  attr :icon_color, :string, required: true

  defp performance_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</h3>
        <.icon name={@icon} class={"w-5 h-5 #{@icon_color}"} />
      </div>
      <p class="text-3xl font-bold text-gray-900 dark:text-white">
        {@value}
        <%= if @unit != "" do %>
          <span class="text-sm font-normal text-gray-500">{@unit}</span>
        <% end %>
      </p>
    </div>
    """
  end

  attr :operations, :map, required: true

  defp operations_table(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">
          Performance by Operation Type
        </h3>
      </div>
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th scope="col" class="px-6 py-3">Operation</th>
              <th scope="col" class="px-6 py-3">Count</th>
              <th scope="col" class="px-6 py-3">Avg Latency (ms)</th>
              <th scope="col" class="px-6 py-3">P95 Latency (ms)</th>
            </tr>
          </thead>
          <tbody>
            <%= if map_size(@operations) == 0 do %>
              <tr>
                <td colspan="4" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                  No operations recorded
                </td>
              </tr>
            <% else %>
              <%= for {operation, stats} <- @operations do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white capitalize">
                    {operation}
                  </td>
                  <td class="px-6 py-4">{stats.count}</td>
                  <td class="px-6 py-4">{Float.round(stats.avg_latency_ms, 2)}</td>
                  <td class="px-6 py-4">{Float.round(stats.p95_latency_ms, 2)}</td>
                </tr>
              <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  attr :message, :string, required: true

  defp empty_state(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 text-center">
      <p class="text-gray-500 dark:text-gray-400">{@message}</p>
    </div>
    """
  end
end
