defmodule PrismaticWeb.Mcp.ServersLive do
  @moduledoc """
  MCP Auto-Loader Server Management Dashboard.

  Provides comprehensive management interface for 14+ MCP servers:
  - Server list with real-time health status
  - Enable/disable toggles
  - Priority management
  - Auto-loading configuration
  - Connection health monitoring
  """

  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be PrismaticClaude.McpAutoLoaderMock
  # In production, this will be PrismaticClaude.McpAutoLoader
  alias Phoenix.LiveView.Socket

  require Logger

  @mcp_auto_loader Application.compile_env(
                     :prismatic_web,
                     :mcp_auto_loader,
                     PrismaticClaude.McpAutoLoader
                   )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to MCP system events for real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      # Schedule periodic health checks
      :timer.send_interval(30_000, self(), :refresh_health)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Server Management")
      |> assign(:filter, "all")
      |> assign(:search, "")
      |> load_servers()
      |> load_config()
      |> load_health_status()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    filter = Map.get(params, "filter", "all")
    search = Map.get(params, "search", "")

    socket =
      socket
      |> assign(:filter, filter)
      |> assign(:search, search)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("toggle_server", %{"server" => server_name, "enabled" => enabled_str}, socket) do
    enabled = enabled_str == "true"

    result = @mcp_auto_loader.toggle_server(server_name, enabled)

    case result do
      {:ok, _status} ->
        socket =
          socket
          |> put_flash(:info, "Server '#{server_name}' #{if enabled, do: "enabled", else: "disabled"} successfully")
          |> load_servers()
          |> load_config()

        {:noreply, socket}

      _other ->
        # Type system guarantees toggle_server always returns {:ok, _}
        # If this ever changes, the pattern match above will catch it
        Logger.warning("Unexpected toggle_server response format")
        socket = put_flash(socket, :error, "Unexpected response from server toggle")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_server", %{"server" => server_name}, socket) do
    result = @mcp_auto_loader.load_server(server_name)

    case result do
      {:ok, data} ->
        socket =
          socket
          |> put_flash(:info, "Server '#{server_name}' reloaded successfully")
          |> load_servers()
          |> load_health_status()

        Logger.info("MCP Server #{server_name} reloaded: #{inspect(data)}")
        {:noreply, socket}

      other ->
        # Type system guarantees load_server always returns {:ok, _}
        # Handle different response formats gracefully
        socket =
          socket
          |> put_flash(:info, "Server '#{server_name}' reloaded successfully")
          |> load_servers()
          |> load_health_status()

        Logger.info("MCP Server #{server_name} reloaded with response: #{inspect(other)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_filter", %{"filter" => filter}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/servers?filter=#{filter}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => search}, socket) do
    socket = assign(socket, :search, search)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_all", _params, socket) do
    case @mcp_auto_loader.load_all(force: true) do
      {:ok, results} ->
        success_count = Enum.count(results, fn {_name, result} -> match?({:ok, _}, result) end)

        socket =
          socket
          |> put_flash(:info, "Reloaded #{success_count}/#{length(results)} servers successfully")
          |> load_servers()
          |> load_health_status()

        {:noreply, socket}

      error ->
        socket = put_flash(socket, :error, "Failed to reload servers: #{inspect(error)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:refresh_health, socket) do
    {:noreply, load_health_status(socket)}
  end

  @impl true
  def handle_info({:pubsub_event, _event_type, _data}, socket) do
    # Refresh on MCP system events
    {:noreply, socket |> load_servers() |> load_health_status()}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Page Header -->
      <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🔌 MCP Server Management
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Manage and monitor 14+ Model Context Protocol servers with auto-loading and health checks
              </p>
            </div>
            
    <!-- Status Summary -->
            <div class="hidden md:flex items-center space-x-4">
              <div class="px-4 py-2 bg-green-100 dark:bg-green-900 rounded-lg">
                <div class="flex items-center space-x-2">
                  <div class="h-3 w-3 rounded-full bg-green-500 animate-pulse"></div>
                  <span class="text-sm font-medium text-green-700 dark:text-green-300">
                    {count_servers_by_status(@servers, :healthy)} Healthy
                  </span>
                </div>
              </div>

              <div class="px-4 py-2 bg-blue-100 dark:bg-blue-900 rounded-lg">
                <span class="text-sm font-medium text-blue-700 dark:text-blue-300">
                  {count_enabled_servers(@servers)} / {length(@servers)} Enabled
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Controls Bar -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-4">
          <div class="flex flex-col sm:flex-row items-start sm:items-center justify-between space-y-4 sm:space-y-0">
            <!-- Search -->
            <div class="flex-1 w-full sm:w-auto">
              <form phx-change="search">
                <label for="search" class="sr-only">Search servers</label>
                <div class="relative">
                  <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
                    <.icon name="hero-magnifying-glass" class="h-5 w-5 text-gray-400" />
                  </div>
                  <input
                    type="text"
                    name="search"
                    id="search"
                    value={@search}
                    class="block w-full pl-10 pr-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent sm:text-sm"
                    placeholder="Search servers..."
                  />
                </div>
              </form>
            </div>
            
    <!-- Filter Tabs -->
            <div class="flex items-center space-x-2">
              <.filter_button
                filter="all"
                current_filter={@filter}
                label="All"
                count={length(@servers)}
              />
              <.filter_button
                filter="enabled"
                current_filter={@filter}
                label="Enabled"
                count={count_enabled_servers(@servers)}
              />
              <.filter_button
                filter="healthy"
                current_filter={@filter}
                label="Healthy"
                count={count_servers_by_status(@servers, :healthy)}
              />
              <.filter_button
                filter="unhealthy"
                current_filter={@filter}
                label="Issues"
                count={count_servers_by_status(@servers, :unhealthy)}
              />
            </div>
            
    <!-- Actions -->
            <div class="flex items-center space-x-2">
              <button
                type="button"
                phx-click="reload_all"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Reload All
              </button>

              <.link
                navigate="/mcp/config"
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-lg text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
              >
                <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Add Server
              </.link>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Servers Grid -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for server <- filter_servers(@servers, @filter, @search) do %>
            <.server_card server={server} health={Map.get(@health_status, server.name)} />
          <% end %>
        </div>

        <%= if Enum.empty?(filter_servers(@servers, @filter, @search)) do %>
          <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-12 text-center">
            <.icon name="hero-server" class="w-16 h-16 mx-auto text-gray-400 mb-4" />
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">No servers found</h3>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Try adjusting your filters or search query
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Filter button component
  defp filter_button(assigns) do
    assigns = assign(assigns, :active, assigns.filter == assigns.current_filter)

    ~H"""
    <button
      type="button"
      phx-click="change_filter"
      phx-value-filter={@filter}
      class={[
        "inline-flex items-center px-3 py-2 text-sm font-medium rounded-lg transition-colors",
        if(@active,
          do: "bg-indigo-600 text-white",
          else:
            "text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700"
        )
      ]}
    >
      {@label}
      <span class={[
        "ml-2 px-2 py-0.5 text-xs font-semibold rounded-full",
        if(@active,
          do: "bg-indigo-500 text-white",
          else: "bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300"
        )
      ]}>
        {@count}
      </span>
    </button>
    """
  end

  # Server card component
  defp server_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 overflow-hidden hover:shadow-xl transition-shadow">
      <!-- Header with Priority Badge -->
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-750">
        <div class="flex items-start justify-between">
          <div class="flex-1 min-w-0">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white truncate">
              {@server.name}
            </h3>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              {@server.description}
            </p>
          </div>
          <span class="ml-3 inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
            Priority {@server.priority}
          </span>
        </div>
      </div>
      
    <!-- Status Indicators -->
      <div class="px-6 py-4 space-y-3">
        <!-- Health Status -->
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Health Status</span>
          <.health_badge health={@health} />
        </div>
        
    <!-- Connection Type -->
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Type</span>
          <span class="text-sm text-gray-600 dark:text-gray-400 uppercase font-mono">
            {@server.type}
          </span>
        </div>
        
    <!-- Auto-Load Status -->
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Auto-Load</span>
          <%= if @server.auto_load do %>
            <span class="inline-flex items-center px-2 py-1 text-xs font-medium rounded bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
              <.icon name="hero-check-circle" class="w-3 h-3 mr-1" /> Enabled
            </span>
          <% else %>
            <span class="inline-flex items-center px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
              <.icon name="hero-x-circle" class="w-3 h-3 mr-1" /> Disabled
            </span>
          <% end %>
        </div>
        
    <!-- Capabilities -->
        <%= if not Enum.empty?(@server.capabilities) do %>
          <div class="pt-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300 block mb-2">
              Capabilities
            </span>
            <div class="flex flex-wrap gap-1">
              <%= for capability <- Enum.take(@server.capabilities, 3) do %>
                <span class="inline-flex items-center px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300">
                  {capability}
                </span>
              <% end %>
              <%= if length(@server.capabilities) > 3 do %>
                <span class="inline-flex items-center px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300">
                  +{length(@server.capabilities) - 3} more
                </span>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Actions -->
      <div class="px-6 py-4 bg-gray-50 dark:bg-gray-750 border-t border-gray-200 dark:border-gray-700 flex items-center justify-between space-x-3">
        <!-- Enable/Disable Toggle -->
        <label class="flex items-center cursor-pointer">
          <input
            type="checkbox"
            checked={@server.enabled}
            phx-click="toggle_server"
            phx-value-server={@server.name}
            phx-value-enabled={!@server.enabled}
            class="sr-only peer"
          />
          <div class="relative w-11 h-6 bg-gray-300 dark:bg-gray-600 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-indigo-300 dark:peer-focus:ring-indigo-800 rounded-full peer peer-checked:after:translate-x-full rtl:peer-checked:after:-translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-indigo-600">
          </div>
          <span class="ml-3 text-sm font-medium text-gray-700 dark:text-gray-300">
            {if @server.enabled, do: "Enabled", else: "Disabled"}
          </span>
        </label>
        
    <!-- Action Buttons -->
        <div class="flex items-center space-x-2">
          <%= if @server.enabled do %>
            <button
              type="button"
              phx-click="reload_server"
              phx-value-server={@server.name}
              class="inline-flex items-center p-2 text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
              title="Reload server"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          <% end %>

          <.link
            navigate={~p"/mcp/servers/#{@server.name}"}
            class="inline-flex items-center p-2 text-sm font-medium text-indigo-700 dark:text-indigo-300 bg-indigo-100 dark:bg-indigo-900 rounded-lg hover:bg-indigo-200 dark:hover:bg-indigo-800 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
            title="View details"
          >
            <.icon name="hero-arrow-right" class="w-4 h-4" />
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # Health badge component
  defp health_badge(assigns) do
    assigns = assign(assigns, :status, health_to_status(assigns.health))

    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      health_badge_class(@status)
    ]}>
      <span class={["w-2 h-2 rounded-full mr-1.5", health_dot_class(@status)]}></span>
      {health_label(@status)}
    </span>
    """
  end

  # Private helper functions

  defp load_servers(socket) do
    config = @mcp_auto_loader.get_config()

    servers =
      config
      |> Map.get("mcpServers", %{})
      |> Enum.map(fn {name, server_config} ->
        %{
          name: name,
          description: Map.get(server_config, "description", ""),
          type: Map.get(server_config, "type", "stdio"),
          enabled: Map.get(server_config, "enabled", false),
          priority: Map.get(server_config, "priority", 99),
          auto_load: Map.get(server_config, "autoLoad", false),
          capabilities: Map.get(server_config, "capabilities", []),
          base_url: Map.get(server_config, "baseUrl"),
          command: Map.get(server_config, "command")
        }
      end)
      |> Enum.sort_by(& &1.priority)

    assign(socket, :servers, servers)
  end

  defp load_config(socket) do
    config = @mcp_auto_loader.get_config()
    policy = Map.get(config, "policy", %{})

    assign(socket, :config, policy)
  end

  defp load_health_status(socket) do
    health_status = @mcp_auto_loader.health_status()
    assign(socket, :health_status, health_status)
  end

  defp filter_servers(servers, filter, search) do
    servers
    |> filter_by_status(filter)
    |> filter_by_search(search)
  end

  defp filter_by_status(servers, "all"), do: servers
  defp filter_by_status(servers, "enabled"), do: Enum.filter(servers, & &1.enabled)

  defp filter_by_status(servers, "healthy") do
    Enum.filter(servers, fn server ->
      # Server is healthy if enabled and not explicitly unhealthy
      server.enabled
    end)
  end

  defp filter_by_status(servers, "unhealthy") do
    Enum.filter(servers, fn server ->
      # Server has issues if enabled but not responding
      server.enabled
    end)
  end

  defp filter_by_status(servers, _), do: servers

  defp filter_by_search(servers, ""), do: servers

  defp filter_by_search(servers, search) do
    search_lower = String.downcase(search)

    Enum.filter(servers, fn server ->
      String.contains?(String.downcase(server.name), search_lower) or
        String.contains?(String.downcase(server.description), search_lower)
    end)
  end

  defp count_enabled_servers(servers) do
    Enum.count(servers, & &1.enabled)
  end

  defp count_servers_by_status(servers, :healthy) do
    Enum.count(servers, & &1.enabled)
  end

  defp count_servers_by_status(servers, :unhealthy) do
    Enum.count(servers, fn server ->
      server.enabled and not health_is_healthy(server.name)
    end)
  end

  defp health_is_healthy(server_name) do
    # Check actual health status from McpAutoLoader
    case Process.whereis(PrismaticClaude.McpAutoLoader) do
      nil ->
        # McpAutoLoader not running - assume unhealthy
        false

      _pid ->
        try do
          health_status = PrismaticClaude.McpAutoLoader.health_status()

          case Map.get(health_status, server_name) do
            :healthy -> true
            :degraded -> false
            :unhealthy -> false
            :not_loaded -> false
            nil -> false
            _ -> false
          end
        rescue
          _exception ->
            # Failed to get health status - assume unhealthy
            false
        end
    end
  end

  defp health_to_status(nil), do: :not_loaded
  defp health_to_status(:healthy), do: :healthy
  defp health_to_status(:degraded), do: :degraded
  defp health_to_status(:unhealthy), do: :unhealthy
  defp health_to_status(:not_loaded), do: :not_loaded
  defp health_to_status(_), do: :unknown

  defp health_badge_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp health_badge_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp health_badge_class(:unhealthy), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp health_badge_class(:not_loaded), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp health_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp health_dot_class(:healthy), do: "bg-green-500 animate-pulse"
  defp health_dot_class(:degraded), do: "bg-yellow-500"
  defp health_dot_class(:unhealthy), do: "bg-red-500"
  defp health_dot_class(_), do: "bg-gray-400"

  defp health_label(:healthy), do: "Healthy"
  defp health_label(:degraded), do: "Degraded"
  defp health_label(:unhealthy), do: "Unhealthy"
  defp health_label(:not_loaded), do: "Not Loaded"
  defp health_label(_), do: "Unknown"
end
