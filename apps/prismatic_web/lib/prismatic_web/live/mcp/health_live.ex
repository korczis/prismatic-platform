defmodule PrismaticWeb.Mcp.HealthLive do
  @moduledoc """
  MCP Health Monitoring Dashboard - Real-time health status for all servers.

  Features:
  - Real-time health dashboard
  - Connection status across all servers  
  - Performance metrics (response times, success rates)
  - Alert configuration for failed servers
  - Historical health data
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
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      :timer.send_interval(5_000, self(), :refresh_health)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Health Monitoring")
      |> load_servers()
      |> load_health_status()
      |> assign(:health_history, [])

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh_health, socket) do
    {:noreply, load_health_status(socket)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Header -->
        <div class="bg-white/[0.03] shadow-lg border-b border-white/5 rounded-lg mb-6">
          <div class="px-6 py-4">
            <h1 class="text-2xl font-bold text-white">
              🏥 MCP Health Monitoring
            </h1>
            <p class="mt-2 text-sm text-gray-400">
              Real-time health status and performance metrics for all MCP servers
            </p>
          </div>
        </div>
        
    <!-- Health Summary Cards -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-6">
          <div class="bg-white/[0.03] shadow-lg rounded-lg border border-white/5 p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm font-medium text-gray-400">Total Servers</p>
                <p class="text-3xl font-bold text-white mt-2">
                  {length(@servers)}
                </p>
              </div>
              <.icon name="hero-server" class="w-12 h-12 text-blue-500" />
            </div>
          </div>

          <div class="bg-white/[0.03] shadow-lg rounded-lg border border-white/5 p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm font-medium text-gray-400">Healthy</p>
                <p class="text-3xl font-bold text-green-400 mt-2">
                  {count_healthy(@servers, @health_status)}
                </p>
              </div>
              <.icon name="hero-check-circle" class="w-12 h-12 text-green-500" />
            </div>
          </div>

          <div class="bg-white/[0.03] shadow-lg rounded-lg border border-white/5 p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm font-medium text-gray-400">Degraded</p>
                <p class="text-3xl font-bold text-yellow-400 mt-2">
                  {count_degraded(@servers, @health_status)}
                </p>
              </div>
              <.icon name="hero-exclamation-triangle" class="w-12 h-12 text-yellow-500" />
            </div>
          </div>

          <div class="bg-white/[0.03] shadow-lg rounded-lg border border-white/5 p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm font-medium text-gray-400">Unhealthy</p>
                <p class="text-3xl font-bold text-red-400 mt-2">
                  {count_unhealthy(@servers, @health_status)}
                </p>
              </div>
              <.icon name="hero-x-circle" class="w-12 h-12 text-red-500" />
            </div>
          </div>
        </div>
        
    <!-- Server Health List -->
        <div class="bg-white/[0.03] shadow-lg rounded-lg border border-white/5">
          <div class="px-6 py-4 border-b border-white/5">
            <h2 class="text-lg font-semibold text-white">Server Health Status</h2>
          </div>

          <div class="divide-y divide-white/5">
            <%= for server <- @servers do %>
              <.server_health_row server={server} health={Map.get(@health_status, server.name)} />
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp server_health_row(assigns) do
    ~H"""
    <div class="px-6 py-4 hover:bg-white/5 hover:bg-gray-750 transition-colors">
      <div class="flex items-center justify-between">
        <div class="flex-1">
          <div class="flex items-center space-x-3">
            <.health_dot health={@health} />
            <div>
              <h3 class="text-sm font-medium text-white">{@server.name}</h3>
              <p class="text-xs text-gray-400">{@server.description}</p>
            </div>
          </div>
        </div>

        <div class="flex items-center space-x-4">
          <.health_badge health={@health} />
          <.link
            navigate={~p"/mcp/servers/#{@server.name}"}
            class="text-indigo-600 hover:text-indigo-700 text-sm font-medium"
          >
            View Details →
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp health_dot(assigns) do
    assigns = assign(assigns, :color, health_dot_color(assigns.health))

    ~H"""
    <div class={["w-3 h-3 rounded-full", @color]}></div>
    """
  end

  defp health_badge(assigns) do
    assigns = assign(assigns, :status, health_to_status(assigns.health))

    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      health_badge_class(@status)
    ]}>
      {health_label(@status)}
    </span>
    """
  end

  defp load_servers(socket) do
    config = @mcp_auto_loader.get_config()

    servers =
      config
      |> Map.get("mcpServers", %{})
      |> Enum.map(fn {name, server_config} ->
        %{
          name: name,
          description: Map.get(server_config, "description", ""),
          enabled: Map.get(server_config, "enabled", false),
          priority: Map.get(server_config, "priority", 99)
        }
      end)
      |> Enum.sort_by(& &1.priority)

    assign(socket, :servers, servers)
  end

  defp load_health_status(socket) do
    health_status = @mcp_auto_loader.health_status()
    assign(socket, :health_status, health_status)
  end

  defp count_healthy(servers, health_status) do
    Enum.count(servers, fn server ->
      Map.get(health_status, server.name) == :healthy
    end)
  end

  defp count_degraded(servers, health_status) do
    Enum.count(servers, fn server ->
      Map.get(health_status, server.name) == :degraded
    end)
  end

  defp count_unhealthy(servers, health_status) do
    Enum.count(servers, fn server ->
      status = Map.get(health_status, server.name)
      status == :unhealthy or (server.enabled and status == :not_loaded)
    end)
  end

  defp health_to_status(nil), do: :not_loaded
  defp health_to_status(:healthy), do: :healthy
  defp health_to_status(:degraded), do: :degraded
  defp health_to_status(:unhealthy), do: :unhealthy
  defp health_to_status(:not_loaded), do: :not_loaded
  defp health_to_status(_), do: :unknown

  defp health_dot_color(:healthy), do: "bg-green-500 animate-pulse"
  defp health_dot_color(:degraded), do: "bg-yellow-500"
  defp health_dot_color(:unhealthy), do: "bg-red-500"
  defp health_dot_color(_), do: "bg-gray-400"

  defp health_badge_class(:healthy), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"
  defp health_badge_class(:degraded), do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"
  defp health_badge_class(:unhealthy), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp health_badge_class(_), do: "bg-gray-100 text-gray-200 bg-white/5 text-gray-200"

  defp health_label(:healthy), do: "Healthy"
  defp health_label(:degraded), do: "Degraded"
  defp health_label(:unhealthy), do: "Unhealthy"
  defp health_label(:not_loaded), do: "Not Loaded"
  defp health_label(_), do: "Unknown"
end
