defmodule PrismaticWeb.Mcp.ConfigLive do
  @moduledoc """
  MCP Server Configuration Page - Add/Edit MCP servers.

  Features:
  - Add new MCP servers
  - Edit existing server configurations
  - Import/export configurations
  - API key management  
  - Connection testing
  - Validation
  """

  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be PrismaticClaude.McpAutoLoaderMock
  # In production, this will be PrismaticClaude.McpAutoLoader
  require Logger

  @mcp_auto_loader Application.compile_env(
                     :prismatic_web,
                     :mcp_auto_loader,
                     PrismaticClaude.McpAutoLoader
                   )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "MCP Configuration")
      |> assign(:mode, :view)
      |> assign(:selected_server, nil)
      |> load_config()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    server_name = Map.get(params, "server")

    socket =
      if server_name do
        socket
        |> assign(:mode, :edit)
        |> assign(:selected_server, server_name)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6">
          <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">
            MCP Server Configuration
          </h1>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Configuration management coming soon. For now, edit .claude/mcp-servers.json directly.
          </p>

          <div class="mt-6">
            <.link
              navigate="/mcp/servers"
              class="text-indigo-600 hover:text-indigo-700 text-sm font-medium"
            >
              ← Back to Servers
            </.link>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp load_config(socket) do
    config = @mcp_auto_loader.get_config()
    assign(socket, :config, config)
  end
end
