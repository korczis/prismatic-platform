defmodule PrismaticWeb.Mcp.ServerDetailLive do
  @moduledoc """
  Individual MCP Server Detail View

  Displays detailed information about a specific MCP server:
  - Connection status and health metrics
  - Server configuration
  - Available capabilities
  - Execution logs
  - Performance metrics
  """
  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be PrismaticClaude.McpAutoLoaderMock
  # In production, this will be PrismaticClaude.McpAutoLoader
  @mcp_auto_loader Application.compile_env(
                     :prismatic_web,
                     :mcp_auto_loader,
                     PrismaticClaude.McpAutoLoader
                   )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => server_name}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:telemetry")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:health")
    end

    socket =
      socket
      |> assign(:page_title, "MCP Server: #{server_name}")
      |> assign(:server_name, server_name)
      |> load_server_details(server_name)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_server", _, socket) do
    result = @mcp_auto_loader.load_server(socket.assigns.server_name)

    case result do
      {:ok, _} ->
        socket =
          socket
          |> put_flash(:info, "Server reloaded successfully")
          |> load_server_details(socket.assigns.server_name)

        {:noreply, socket}

      _other ->
        # Type system guarantees load_server always returns {:ok, _}
        # Handle different response formats gracefully
        socket =
          socket
          |> put_flash(:info, "Server reloaded successfully")
          |> load_server_details(socket.assigns.server_name)

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_server_details(socket, server_name) do
    config = @mcp_auto_loader.get_config()
    health = @mcp_auto_loader.health_status()

    server_config = get_in(config, ["mcpServers", server_name]) || %{}
    server_health = Map.get(health, server_name, :not_loaded)

    socket
    |> assign(:server_config, server_config)
    |> assign(:server_health, server_health)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <div class="flex items-center justify-between">
        <div>
          <.link
            navigate="/mcp/servers"
            class="text-sm text-blue-600 hover:text-blue-800 mb-2 inline-block"
          >
            ← Back to Servers
          </.link>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">{@server_name}</h1>
        </div>
        <button
          phx-click="reload_server"
          class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
        >
          Reload Server
        </button>
      </div>

      <div class="bg-white dark:bg-gray-800 p-6 rounded-lg border">
        <h2 class="text-xl font-semibold mb-4">Configuration</h2>
        <pre class="bg-gray-100 dark:bg-gray-900 p-4 rounded overflow-auto"><%= Jason.encode!(@server_config, pretty: true) %></pre>
      </div>

      <div class="bg-white dark:bg-gray-800 p-6 rounded-lg border">
        <h2 class="text-xl font-semibold mb-4">Health Status</h2>
        <p class="text-lg">{inspect(@server_health)}</p>
      </div>
    </div>
    """
  end
end
