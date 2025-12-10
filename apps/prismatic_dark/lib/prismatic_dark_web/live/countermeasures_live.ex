defmodule PrismaticDarkWeb.CountermeasuresLive do
  @moduledoc """
  LiveView for learning about countermeasures.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Countermeasures - PrismaticDark")}
  end

  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold">Countermeasures</h1>
      <p class="text-gray-600">Learn defensive countermeasures - Coming Soon</p>
    </div>
    """
  end
end
