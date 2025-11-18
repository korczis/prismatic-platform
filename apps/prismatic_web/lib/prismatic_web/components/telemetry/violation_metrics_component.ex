defmodule PrismaticWeb.Components.Telemetry.ViolationMetricsComponent do
  @moduledoc """
  Mycelial Component: Violation Metrics Display

  ## Mycelial Architecture Pattern

  This component represents a **nutrient processor node** in the telemetry mycelial network:

  - **Input Hyphae**: Receives violation_summary from parent LiveView
  - **Processing**: Formats and visualizes violation data
  - **Output**: Renders cards, charts, and tables
  - **Real-time**: Updates via assign changes (no direct PubSub)

  ## Nutrient Structure

  The violation_summary map contains:
  - `total`: Total violation count
  - `by_channel`: Map of violations by channel (%{irc: n, mcp: m})
  - `recent`: List of recent violations (last 10)
  - `trend`: List of violation counts over time

  ## Usage

      <.violation_metrics violation_summary={@violation_summary} />

  """
  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  attr :violation_summary, :map, required: true, doc: "Violation metrics data structure"

  @spec violation_metrics(term()) :: term()
  def violation_metrics(assigns) do
    ~H"""
    <div class="mb-6">
      <h2 class="text-2xl font-semibold text-gray-900 dark:text-white mb-4">
        Guardrails Violations
      </h2>
      
    <!-- Violation Cards Grid -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-4">
        <.metric_card
          title="Total Violations"
          value={@violation_summary.total}
          icon="hero-exclamation-triangle"
          icon_color="text-red-500"
        />

        <.metric_card
          title="IRC Violations"
          value={Map.get(@violation_summary.by_channel, :irc, 0)}
          icon="hero-chat-bubble-left-right"
          icon_color="text-orange-500"
        />

        <.metric_card
          title="MCP Violations"
          value={Map.get(@violation_summary.by_channel, :mcp, 0)}
          icon="hero-shield-exclamation"
          icon_color="text-yellow-500"
        />
      </div>
      
    <!-- Violation Trend Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-4">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Violations Trend (Last Hour)
        </h3>
        <canvas
          id="violation-chart"
          phx-hook="ViolationChart"
          data-trend={Jason.encode!(format_violation_trend(@violation_summary))}
        >
        </canvas>
      </div>
      
    <!-- Recent Violations Table -->
      <.violations_table violations={@violation_summary.recent} />
    </div>
    """
  end

  # Private Components

  attr :title, :string, required: true
  attr :value, :integer, required: true
  attr :icon, :string, required: true
  attr :icon_color, :string, required: true

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</h3>
        <.icon name={@icon} class={"w-5 h-5 #{@icon_color}"} />
      </div>
      <p class="text-3xl font-bold text-gray-900 dark:text-white">
        {@value}
      </p>
    </div>
    """
  end

  attr :violations, :list, required: true

  defp violations_table(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">
          Recent Violations (Last 10)
        </h3>
      </div>
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th scope="col" class="px-6 py-3">Channel</th>
              <th scope="col" class="px-6 py-3">Reason</th>
              <th scope="col" class="px-6 py-3">Timestamp</th>
            </tr>
          </thead>
          <tbody>
            <%= if Enum.empty?(@violations) do %>
              <tr>
                <td colspan="3" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                  No violations recorded
                </td>
              </tr>
            <% else %>
              <%= for violation <- @violations do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4">
                    <span class={[
                      "px-2 py-1 rounded text-xs font-medium",
                      channel_badge_class(violation.channel)
                    ]}>
                      {violation.channel}
                    </span>
                  </td>
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    {violation.reason}
                  </td>
                  <td class="px-6 py-4">
                    {format_datetime(violation.timestamp)}
                  </td>
                </tr>
              <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp format_violation_trend(violation_summary) do
    trend_data = violation_summary.trend || []

    %{
      labels: Enum.map(0..(length(trend_data) - 1), fn i -> "T-#{length(trend_data) - i - 1}" end),
      data: trend_data
    }
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp channel_badge_class(:irc), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp channel_badge_class(:mcp), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp channel_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
end
