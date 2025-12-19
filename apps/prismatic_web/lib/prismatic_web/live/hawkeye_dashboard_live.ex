defmodule PrismaticWeb.HawkeyeDashboardLive do
  @moduledoc """
  HAWKEYE Dashboard - Main application dashboard (Issue #291)

  Real-time visitor intelligence dashboard showing:
  - Active visitors and sessions
  - Company identification pipeline
  - Intent signals and scoring
  - Recent enrichment activity
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:active_tab, :dashboard)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Welcome to HAWKEYE Dashboard
        </h3>
        <p class="text-gray-600 dark:text-gray-400">
          Real-time visitor intelligence dashboard coming soon (Issue #291).
        </p>
      </div>
    </div>
    """
  end
end
