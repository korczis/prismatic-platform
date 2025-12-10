defmodule PrismaticDarkWeb.OSINTSimulationLive do
  @moduledoc """
  LiveView for OSINT simulation exercises.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "OSINT Simulation - PrismaticDark")}
  end

  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold">OSINT Simulation</h1>
      <p class="text-gray-600">Practice OSINT techniques with synthetic data - Coming Soon</p>
    </div>
    """
  end
end
