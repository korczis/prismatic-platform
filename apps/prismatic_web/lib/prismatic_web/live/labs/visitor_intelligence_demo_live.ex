defmodule PrismaticWeb.Labs.VisitorIntelligenceDemoLive do
  @moduledoc """
  Demo LiveView for Visitor Intelligence - HAWKEYE project.

  Stub implementation - full UI to be implemented in Phase 3.
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Visitor Intelligence Demo")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold mb-4">Visitor Intelligence Demo</h1>
      <p class="text-gray-600">Coming soon - HAWKEYE Phase 3</p>
    </div>
    """
  end
end
