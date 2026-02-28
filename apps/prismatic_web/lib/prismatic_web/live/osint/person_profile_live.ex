defmodule PrismaticWeb.Osint.PersonProfileLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Person Profile")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold text-white mb-4">Person Profile</h1>
      <p class="text-gray-400">Detailed profile view coming soon.</p>
    </div>
    """
  end
end
