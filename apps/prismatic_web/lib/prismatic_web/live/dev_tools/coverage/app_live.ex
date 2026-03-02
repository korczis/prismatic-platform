defmodule PrismaticWeb.DevTools.Coverage.AppLive do
  @moduledoc """
  LiveView for coverage details of a specific umbrella app.

  Shows module-level coverage statistics and navigates to module details.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(%{"app" => app_name}, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Coverage: #{app_name}")
      |> assign(:app_name, app_name)
      |> assign(:modules, [])

    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <h1 class="text-2xl font-bold mb-6">Coverage: <%= @app_name %></h1>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold mb-4">Modules</h2>
        <%= if Enum.empty?(@modules) do %>
          <p class="text-gray-500">No coverage data available for this app.</p>
          <p class="text-gray-500 mt-2">Run <code>mix test --cover</code> to generate coverage data.</p>
        <% else %>
          <ul class="space-y-2">
            <%= for module <- @modules do %>
              <li>
                <.link navigate={~p"/dev/coverage/#{@app_name}/#{module.name}"} class="text-blue-600 hover:underline">
                  <%= module.name %> (<%= module.coverage %>%)
                </.link>
              </li>
            <% end %>
          </ul>
        <% end %>
      </div>
    </div>
    """
  end
end
