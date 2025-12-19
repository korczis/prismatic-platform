defmodule PrismaticWeb.HawkeyeScriptLive do
  @moduledoc """
  HAWKEYE Script - Tracking script management (Future)

  Script features:
  - JavaScript tracking code snippet
  - Installation instructions
  - Domain whitelist configuration
  - Script verification and testing
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Tracking Script")
     |> assign(:active_tab, :script)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Tracking Script
        </h3>
        <p class="text-gray-600 dark:text-gray-400">
          Script installation and configuration coming in future release.
        </p>
      </div>
    </div>
    """
  end
end
