defmodule PrismaticWeb.HawkeyePersonLive do
  @moduledoc """
  HAWKEYE Person Intelligence - Individual visitor profiles (Issue #292)

  Person-level intelligence features:
  - Candidate shortlist with confidence scores
  - Contact information (when available)
  - Professional background inference
  - Behavioral patterns and intent signals
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Person Intelligence")
     |> assign(:active_tab, :person)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Person Intelligence
        </h3>
        <p class="text-gray-600 dark:text-gray-400">
          Individual visitor profiling coming soon (Issue #292).
        </p>
      </div>
    </div>
    """
  end
end
