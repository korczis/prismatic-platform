defmodule PrismaticWeb.DevTools.Coverage.IndexLive do
  @moduledoc """
  LiveView for the Coverage index page in Developer Tools.

  Displays overall test coverage statistics across umbrella apps.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.DevTools.Coverage.DataLoader

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    summary = DataLoader.get_summary()

    socket =
      socket
      |> assign(:page_title, "Test Coverage")
      |> assign(:summary, summary)

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <h1 class="text-2xl font-bold mb-6">Test Coverage Overview</h1>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
        <div class="grid grid-cols-3 gap-4">
          <div class="text-center">
            <p class="text-3xl font-bold text-blue-600"><%= @summary.coverage_percentage %>%</p>
            <p class="text-gray-500">Overall Coverage</p>
          </div>
          <div class="text-center">
            <p class="text-3xl font-bold text-green-600"><%= @summary.covered_lines %></p>
            <p class="text-gray-500">Covered Lines</p>
          </div>
          <div class="text-center">
            <p class="text-3xl font-bold text-gray-600"><%= @summary.total_lines %></p>
            <p class="text-gray-500">Total Lines</p>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4">Coverage by App</h2>
        <p class="text-gray-500">Run <code>mix test --cover</code> to generate coverage data.</p>
      </div>
    </div>
    """
  end
end
