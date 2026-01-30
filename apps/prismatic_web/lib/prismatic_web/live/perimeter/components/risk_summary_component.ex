defmodule PrismaticWeb.Perimeter.Components.RiskSummaryComponent do
  @moduledoc """
  Risk Summary Display Component.

  Displays risk breakdown including:
  - Risk category breakdown with progress bars
  - Risk trend visualization (placeholder for chart)
  - High-risk domain count
  - Threat intelligence summary

  ## Usage

      <.live_component
        module={RiskSummaryComponent}
        id="risk-summary"
        metrics={@metrics}
        risk_trend={@risk_trend}
      />

  ## Required Assigns

  - `metrics` - Dashboard metrics map with risk_metrics and threat_intel
  - `risk_trend` - List of historical risk scores for trend visualization
  """
  use PrismaticWeb, :live_component

  @impl true
  def render(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-700 h-full">
      <h3 class="text-lg font-semibold text-white mb-6">Risk Analysis</h3>
      
    <!-- Risk Level Overview -->
      <div class="grid grid-cols-2 gap-4 mb-6">
        <div class="bg-gray-700/50 rounded-lg p-4">
          <p class="text-gray-400 text-sm mb-1">Average Risk Score</p>
          <p class={"text-2xl font-bold #{risk_color(@metrics.risk_metrics.average_score)}"}>
            {Float.round(@metrics.risk_metrics.average_score * 100, 1)}%
          </p>
        </div>
        <div class="bg-gray-700/50 rounded-lg p-4">
          <p class="text-gray-400 text-sm mb-1">High Risk Domains</p>
          <p class="text-2xl font-bold text-orange-400">{@metrics.risk_metrics.high_risk_domains}</p>
        </div>
      </div>
      
    <!-- Risk Trend Visualization -->
      <div class="mb-6">
        <h4 class="text-sm font-medium text-gray-400 mb-3">7-Day Risk Trend</h4>
        <div class="flex items-end justify-between h-24 space-x-2">
          <%= for point <- @risk_trend do %>
            <div class="flex-1 flex flex-col items-center">
              <div
                class={"w-full rounded-t #{bar_color(point.score)}"}
                style={"height: #{point.score * 100}px"}
              >
              </div>
              <span class="text-xs text-gray-500 mt-1">{Calendar.strftime(point.date, "%d")}</span>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Threat Intelligence Summary -->
      <div>
        <h4 class="text-sm font-medium text-gray-400 mb-3">Threat Intelligence</h4>
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <span class="text-gray-300">Active IOCs</span>
            <span class="text-white font-medium">{@metrics.threat_intel.active_iocs}</span>
          </div>
          <div class="flex items-center justify-between">
            <span class="text-gray-300">New Threats (7d)</span>
            <span class="text-red-400 font-medium">+{@metrics.threat_intel.new_threats_7d}</span>
          </div>
          <div class="flex items-center justify-between">
            <span class="text-gray-300">Resolved Threats (7d)</span>
            <span class="text-green-400 font-medium">-{@metrics.threat_intel.resolved_threats_7d}</span>
          </div>
        </div>
      </div>
      
    <!-- Risk Level Indicator -->
      <div class="mt-6 pt-4 border-t border-gray-700">
        <div class="flex items-center justify-between">
          <span class="text-gray-400 text-sm">Overall Risk Level</span>
          <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{risk_level_badge(@metrics.summary.risk_level)}"}>
            {@metrics.summary.risk_level |> Atom.to_string() |> String.capitalize()}
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp risk_color(score) when score >= 0.7, do: "text-red-400"
  defp risk_color(score) when score >= 0.5, do: "text-orange-400"
  defp risk_color(score) when score >= 0.3, do: "text-yellow-400"
  defp risk_color(_), do: "text-green-400"

  defp bar_color(score) when score >= 0.7, do: "bg-red-500"
  defp bar_color(score) when score >= 0.5, do: "bg-orange-500"
  defp bar_color(score) when score >= 0.3, do: "bg-yellow-500"
  defp bar_color(_), do: "bg-green-500"

  defp risk_level_badge(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp risk_level_badge(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp risk_level_badge(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp risk_level_badge(:low), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp risk_level_badge(:minimal), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp risk_level_badge(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
end
