defmodule PrismaticWeb.HawkeyeSupportLive do
  @moduledoc """
  HAWKEYE Support - Help and documentation (Future)

  Support features:
  - Knowledge base articles
  - Video tutorials
  - API documentation
  - Contact support form
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Support")
     |> assign(:active_tab, :support)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Support & Documentation
        </h3>
        <p class="text-gray-600 dark:text-gray-400">
          Help resources and documentation coming in future release.
        </p>
      </div>
    </div>
    """
  end
end
