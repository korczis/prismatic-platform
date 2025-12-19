defmodule PrismaticWeb.HawkeyeCompanyLive do
  @moduledoc """
  HAWKEYE Company Intelligence - Organization-level insights (Issue #292)

  Company-level intelligence features:
  - Company identification and firmographics
  - Visit patterns and engagement metrics
  - Intent signals and buying journey
  - Technology stack and market position
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Company Intelligence")
     |> assign(:active_tab, :company)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Company Intelligence
        </h3>
        <p class="text-gray-600 dark:text-gray-400">
          Organization-level insights coming soon (Issue #292).
        </p>
      </div>
    </div>
    """
  end
end
