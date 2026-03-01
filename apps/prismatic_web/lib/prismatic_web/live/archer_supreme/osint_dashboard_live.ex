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
    <div class="min-h-screen bg-gray-950 p-8">
      <h1 class="text-3xl font-bold mb-8 text-white">OSINT Intelligence Dashboard</h1>
      <div class="grid grid-cols-1 lg:grid-cols-5 gap-4 mb-8">
        <div class="bg-green-500/10 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-green-800 text-green-300">{@confidence_distribution.confirmed}</p>
          <p class="text-sm text-gray-400">Confirmed</p>
        </div>
        <div class="bg-blue-500/10 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-blue-800 text-blue-300">{@confidence_distribution.probable}</p>
          <p class="text-sm text-gray-400">Probable</p>
        </div>
        <div class="bg-yellow-500/10 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-yellow-300">{@confidence_distribution.possible}</p>
          <p class="text-sm text-gray-400">Possible</p>
        </div>
        <div class="bg-orange-500/10 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-orange-800 text-orange-300">{@confidence_distribution.unlikely}</p>
          <p class="text-sm text-gray-400">Unlikely</p>
        </div>
        <div class="bg-white/5 p-4 rounded-lg text-center">
          <p class="text-2xl font-bold text-gray-200">{@confidence_distribution.unconfirmed}</p>
          <p class="text-sm text-gray-400">Unconfirmed</p>
        </div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow overflow-hidden">
        <table class="min-w-full">
          <thead class="bg-white/[0.03]">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Target</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Sources</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Confidence</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Level</th>
            </tr>
          </thead>
          <tbody class="bg-white/[0.03] divide-y divide-white/5">
            <%= for report <- @intelligence_reports do %>
              <tr>
                <td class="px-6 py-4 text-sm font-medium text-white">{report.target}</td>
                <td class="px-6 py-4 text-sm text-gray-300">{report.sources}</td>
                <td class="px-6 py-4 text-sm text-gray-300">{trunc(report.confidence * 100)}%</td>
                <td class="px-6 py-4 text-sm">
                  <span class="px-2 py-1 bg-green-500/10 text-green-800 text-green-300 text-xs rounded">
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
