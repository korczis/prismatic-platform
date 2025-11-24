defmodule PrismaticWeb.ArcherSupreme.OsintDashboardLive do
  @moduledoc """
  LiveView for ARCHER SUPREME OSINT Domain Adapter with source visualization.

  Task T8.2: LiveView OSINT dashboard with source visualization and confidence metrics

  Pattern Library Reference:
  - Module: PrismaticPatterns.ArcherSupreme.Adapters.OsintDomainAdapter
  - Confidence Levels: confirmed (≥0.95), probable (≥0.80), possible (≥0.60), unlikely (≥0.30), unconfirmed (≤0.10)
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "OSINT Dashboard")
     |> assign(:intelligence_reports, fetch_intelligence_reports())
     |> assign(:confidence_distribution, fetch_confidence_distribution())}
  end

  defp fetch_intelligence_reports do
    [
      %{id: "report-001", target: "Company XYZ", sources: 5, confidence: 0.95, level: :confirmed},
      %{id: "report-002", target: "Person ABC", sources: 3, confidence: 0.82, level: :probable},
      %{id: "report-003", target: "Network DEF", sources: 2, confidence: 0.65, level: :possible}
    ]
  end

  defp fetch_confidence_distribution, do: %{confirmed: 45, probable: 30, possible: 20, unlikely: 3, unconfirmed: 2}

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 p-8">
      <h1 class="text-3xl font-bold mb-8 text-gray-900 dark:text-white">OSINT Intelligence Dashboard</h1>
      <div class="grid grid-cols-1 md:grid-cols-5 gap-4 mb-8">
        <div class="bg-green-100 dark:bg-green-900 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-green-800 dark:text-green-200">{@confidence_distribution.confirmed}</p>
          <p class="text-sm text-gray-600 dark:text-gray-400">Confirmed</p>
        </div>
        <div class="bg-blue-100 dark:bg-blue-900 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-blue-800 dark:text-blue-200">{@confidence_distribution.probable}</p>
          <p class="text-sm text-gray-600 dark:text-gray-400">Probable</p>
        </div>
        <div class="bg-yellow-100 dark:bg-yellow-900 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-yellow-800 dark:text-yellow-200">{@confidence_distribution.possible}</p>
          <p class="text-sm text-gray-600 dark:text-gray-400">Possible</p>
        </div>
        <div class="bg-orange-100 dark:bg-orange-900 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-orange-800 dark:text-orange-200">{@confidence_distribution.unlikely}</p>
          <p class="text-sm text-gray-600 dark:text-gray-400">Unlikely</p>
        </div>
        <div class="bg-gray-100 dark:bg-gray-700 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-gray-800 dark:text-gray-200">{@confidence_distribution.unconfirmed}</p>
          <p class="text-sm text-gray-600 dark:text-gray-400">Unconfirmed</p>
        </div>
      </div>
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <table class="min-w-full">
          <thead class="bg-gray-50 dark:bg-gray-700">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">Target</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">Sources</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">Confidence</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">Level</th>
            </tr>
          </thead>
          <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
            <%= for report <- @intelligence_reports do %>
              <tr>
                <td class="px-6 py-4 text-sm font-medium text-gray-900 dark:text-white">{report.target}</td>
                <td class="px-6 py-4 text-sm text-gray-700 dark:text-gray-300">{report.sources}</td>
                <td class="px-6 py-4 text-sm text-gray-700 dark:text-gray-300">{trunc(report.confidence * 100)}%</td>
                <td class="px-6 py-4 text-sm">
                  <span class="px-2 py-1 bg-green-100 dark:bg-green-900 text-green-800 dark:text-green-200 text-xs rounded">
                    {String.upcase(to_string(report.level))}
                  </span>
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end
end
