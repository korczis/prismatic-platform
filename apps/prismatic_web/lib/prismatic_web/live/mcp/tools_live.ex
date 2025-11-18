defmodule PrismaticWeb.Mcp.ToolsLive do
  @moduledoc """
  MCP Tools Registry and Execution Dashboard.

  Provides comprehensive interface for MCP tools:
  - Tool registry from all connected servers
  - Tool execution history
  - Real-time status monitoring
  - Filter by server and category
  - Execute tools with parameter validation
  """

  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be Prismatic.MCP.ServerMock
  # In production, this will be Prismatic.MCP.Server
  require Logger

  @mcp_server Application.compile_env(
                :prismatic_web,
                :mcp_server,
                Prismatic.MCP.Server
              )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to MCP system events for tool updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:tools")

      # Schedule periodic refresh
      :timer.send_interval(15_000, self(), :refresh_tools)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Tools")
      |> assign(:filter_server, "all")
      |> assign(:search, "")
      |> load_tools()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    filter_server = Map.get(params, "server", "all")
    search = Map.get(params, "search", "")

    socket =
      socket
      |> assign(:filter_server, filter_server)
      |> assign(:search, search)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_server", %{"server" => server}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/tools?server=#{server}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => search}, socket) do
    {:noreply,
     socket
     |> assign(:search, search)
     |> apply_filters()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_tool", %{"tool" => tool_name}, socket) do
    # Tool execution would open a modal with parameter form
    Logger.info("Tool execution requested: #{tool_name}")

    {:noreply, put_flash(socket, :info, "Tool execution: #{tool_name} (parameter form would open)")}
  end

  @impl true
  def handle_info(:refresh_tools, socket) do
    {:noreply, load_tools(socket)}
  end

  @impl true
  def handle_info({:tool_executed, _event}, socket) do
    {:noreply, load_tools(socket)}
  end

  @impl true
  def handle_info({:pubsub_event, "system.health", payload}, socket) do
    Logger.debug("Received system.health pubsub event: #{inspect(payload)}")

    socket = assign(socket, :system_health, payload)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:pubsub_event, _topic, _payload}, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Page Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">MCP Tools</h1>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Available tools from all connected MCP servers
          </p>
        </div>

        <div class="flex items-center space-x-3">
          <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
            {length(@tools)} tools
          </span>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="flex flex-col sm:flex-row gap-4">
        <!-- Server Filter -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Filter by Server
          </label>
          <select
            phx-change="filter_server"
            name="server"
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="all">All Servers</option>
            <option value="prismatic-mcp">Prismatic MCP</option>
            <option value="context7">Context7</option>
            <option value="github">GitHub</option>
            <option value="postgres">PostgreSQL</option>
          </select>
        </div>
        
    <!-- Search -->
        <div class="flex-1">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Search Tools
          </label>
          <input
            type="text"
            phx-change="search"
            phx-debounce="300"
            name="search"
            value={@search}
            placeholder="Search by name or description..."
            class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
          />
        </div>
      </div>
      
    <!-- Tools Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for tool <- @filtered_tools do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4 hover:shadow-md transition-shadow">
            <div class="flex items-start justify-between mb-3">
              <h3 class="font-semibold text-gray-900 dark:text-white text-sm">
                {tool["name"]}
              </h3>
              <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-200">
                {extract_server_name(tool["name"])}
              </span>
            </div>

            <p class="text-sm text-gray-600 dark:text-gray-400 mb-4 line-clamp-2">
              {tool["description"]}
            </p>

            <button
              phx-click="execute_tool"
              phx-value-tool={tool["name"]}
              class="w-full px-4 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg focus:outline-none focus:ring-2 focus:ring-indigo-500"
            >
              Execute Tool
            </button>
          </div>
        <% end %>
      </div>

      <%= if Enum.empty?(@filtered_tools) do %>
        <div class="text-center py-12">
          <p class="text-gray-500 dark:text-gray-400">No tools found</p>
        </div>
      <% end %>
    </div>
    """
  end

  ## Private Functions

  defp load_tools(socket) do
    # Fetch tools from MCP Server
    tools =
      case @mcp_server.handle_request(%{
             "jsonrpc" => "2.0",
             "id" => "tools-list",
             "method" => "tools/list"
           }) do
        %{"result" => %{"tools" => tools}} -> tools
        _ -> []
      end

    socket
    |> assign(:tools, tools)
    |> apply_filters()
  end

  defp apply_filters(socket) do
    tools = socket.assigns.tools
    filter_server = socket.assigns.filter_server
    search = socket.assigns.search

    filtered_tools =
      tools
      |> filter_by_server(filter_server)
      |> filter_by_search(search)

    assign(socket, :filtered_tools, filtered_tools)
  end

  defp filter_by_server(tools, "all"), do: tools

  defp filter_by_server(tools, server) do
    Enum.filter(tools, fn tool ->
      String.starts_with?(tool["name"], server <> ".")
    end)
  end

  defp filter_by_search(tools, ""), do: tools

  defp filter_by_search(tools, search) do
    search_lower = String.downcase(search)

    Enum.filter(tools, fn tool ->
      String.contains?(String.downcase(tool["name"]), search_lower) ||
        String.contains?(String.downcase(tool["description"] || ""), search_lower)
    end)
  end

  defp extract_server_name(tool_name) do
    case String.split(tool_name, ".", parts: 2) do
      [server, _] -> server
      _ -> "unknown"
    end
  end
end
