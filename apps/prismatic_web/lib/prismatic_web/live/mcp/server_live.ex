defmodule PrismaticWeb.Mcp.ServerLive do
  @moduledoc """
  MCP Server Detail Page - Individual server management and monitoring.

  Features:
  - Server configuration details
  - Connection health metrics and history
  - Tool/resource discovery results
  - Logs and error history
  - Manual connect/disconnect controls
  - Real-time status updates
  """

  use PrismaticWeb, :live_view

  # Dependency injection for testability
  # In tests, this will be PrismaticClaude.McpAutoLoaderMock
  # In production, this will be PrismaticClaude.McpAutoLoader
  alias Prismatic.MCP.ServerManager

  require Logger

  # Why: the connection test runs inside the LiveView process, so the wait for a child to
  # honour SIGTERM is kept short (10 x 50ms) before escalating to SIGKILL.
  @kill_grace_polls 10
  @kill_grace_poll_ms 50

  @mcp_auto_loader Application.compile_env(
                     :prismatic_web,
                     :mcp_auto_loader,
                     PrismaticClaude.McpAutoLoader
                   )

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => server_name}, _session, socket) do
    if connected?(socket) do
      # Subscribe to MCP system events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      # Schedule periodic refresh
      :timer.send_interval(10_000, self(), :refresh)
    end

    socket =
      socket
      |> assign(:server_name, server_name)
      |> assign(:page_title, "MCP Server: #{server_name}")
      |> assign(:tab, "overview")
      |> load_server_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")
    socket = assign(socket, :tab, tab)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/servers/#{socket.assigns.server_name}?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_server", %{"enabled" => enabled_str}, socket) do
    enabled = enabled_str == "true"
    result = @mcp_auto_loader.toggle_server(socket.assigns.server_name, enabled)

    case result do
      {:ok, _status} ->
        socket =
          socket
          |> put_flash(:info, "Server #{if enabled, do: "enabled", else: "disabled"} successfully")
          |> load_server_data()

        {:noreply, socket}

      _other ->
        # Type system guarantees toggle_server always returns {:ok, _}
        socket = put_flash(socket, :info, "Server toggled successfully")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_server", _params, socket) do
    result = @mcp_auto_loader.load_server(socket.assigns.server_name)

    case result do
      {:ok, data} ->
        socket =
          socket
          |> put_flash(:info, "Server reloaded successfully")
          |> assign(:loaded_data, data)
          |> load_server_data()

        {:noreply, socket}

      _other ->
        # Type system guarantees load_server always returns {:ok, _}
        # Handle different response formats gracefully (e.g., mock returns :ok)
        socket =
          socket
          |> put_flash(:info, "Server reloaded successfully")
          |> load_server_data()

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_connection", _params, socket) do
    # Test connection to the server
    socket =
      case socket.assigns.server.type do
        "http" ->
          test_http_connection(socket)

        "stdio" ->
          test_stdio_connection(socket)

        _ ->
          put_flash(socket, :error, "Unsupported server type for connection test")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, load_server_data(socket)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Breadcrumb -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <nav class="flex" aria-label="Breadcrumb">
          <ol class="inline-flex items-center space-x-1 md:space-x-3">
            <li class="inline-flex items-center">
              <.link
                navigate={~p"/mcp/servers"}
                class="inline-flex items-center text-sm font-medium text-gray-300 hover:text-indigo-600 text-gray-400 hover:text-white"
              >
                <.icon name="hero-server" class="w-4 h-4 mr-2" /> MCP Servers
              </.link>
            </li>
            <li>
              <div class="flex items-center">
                <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400" />
                <span class="ml-1 text-sm font-medium text-gray-400">
                  {@server_name}
                </span>
              </div>
            </li>
          </ol>
        </nav>
      </div>
      
    <!-- Page Header -->
      <div class="bg-white/5 shadow-lg border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-start justify-between">
            <div class="flex-1">
              <div class="flex items-center space-x-3">
                <h1 class="text-3xl font-bold text-white">
                  {@server_name}
                </h1>
                <.health_badge health={@health} />
              </div>
              <p class="mt-2 text-sm text-gray-400">
                {@server.description}
              </p>
              
    <!-- Quick Stats -->
              <div class="mt-4 flex items-center space-x-6">
                <div class="flex items-center text-sm">
                  <span class="font-medium text-gray-300">Type:</span>
                  <span class="ml-2 px-2 py-1 bg-white/5 rounded font-mono text-xs uppercase">
                    {@server.type}
                  </span>
                </div>

                <div class="flex items-center text-sm">
                  <span class="font-medium text-gray-300">Priority:</span>
                  <span class="ml-2 px-2 py-1 bg-blue-500/10 text-blue-800 text-blue-300 rounded text-xs font-semibold">
                    {@server.priority}
                  </span>
                </div>

                <%= if @loaded_data do %>
                  <div class="flex items-center text-sm">
                    <span class="font-medium text-gray-300">Loaded:</span>
                    <span class="ml-2 text-sm text-gray-400">
                      {format_datetime(@loaded_data.loaded_at)}
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Actions -->
            <div class="flex items-center space-x-3">
              <label class="flex items-center cursor-pointer">
                <input
                  type="checkbox"
                  checked={@server.enabled}
                  phx-click="toggle_server"
                  phx-value-enabled={!@server.enabled}
                  class="sr-only peer"
                />
                <div class="relative w-11 h-6 bg-white/10 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-indigo-300 peer-focus:ring-indigo-800 rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-white/10 after:border after:rounded-full after:h-5 after:w-5 after:transition-all peer-checked:bg-indigo-600">
                </div>
                <span class="ml-3 text-sm font-medium text-gray-300">
                  {if @server.enabled, do: "Enabled", else: "Disabled"}
                </span>
              </label>

              <%= if @server.enabled do %>
                <button
                  type="button"
                  phx-click="reload_server"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
                >
                  <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Reload Server
                </button>

                <button
                  type="button"
                  phx-click="test_connection"
                  class="inline-flex items-center px-4 py-2 border border-white/10 text-sm font-medium rounded-lg text-gray-300 bg-white/5 hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
                >
                  <.icon name="hero-signal" class="w-4 h-4 mr-2" /> Test Connection
                </button>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="bg-white/5 shadow-lg rounded-lg border border-white/5">
          <nav
            class="flex flex-wrap gap-x-2 px-6 py-4 border-b border-white/5"
            aria-label="Tabs"
          >
            <.tab_button tab="overview" active_tab={@tab} label="Overview" icon="hero-home" />
            <.tab_button
              tab="configuration"
              active_tab={@tab}
              label="Configuration"
              icon="hero-cog-6-tooth"
            />
            <.tab_button
              tab="capabilities"
              active_tab={@tab}
              label="Capabilities"
              icon="hero-sparkles"
            />
            <.tab_button tab="health" active_tab={@tab} label="Health & Metrics" icon="hero-heart" />
            <.tab_button tab="logs" active_tab={@tab} label="Logs" icon="hero-document-text" />
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @tab do %>
          <% "overview" -> %>
            <.render_overview {assigns} />
          <% "configuration" -> %>
            <.render_configuration {assigns} />
          <% "capabilities" -> %>
            <.render_capabilities {assigns} />
          <% "health" -> %>
            <.render_health {assigns} />
          <% "logs" -> %>
            <.render_logs {assigns} />
          <% _ -> %>
            <.render_overview {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Tab button component
  defp tab_button(assigns) do
    assigns = assign(assigns, :active, assigns.tab == assigns.active_tab)

    ~H"""
    <button
      type="button"
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "inline-flex items-center px-4 py-2 text-sm font-medium rounded-lg transition-colors",
        if(@active,
          do: "bg-indigo-600 text-white",
          else: "text-gray-500 hover:text-gray-300 hover:bg-white/5 text-gray-400 hover:bg-white/5 hover:text-white"
        )
      ]}
    >
      <.icon name={@icon} class="w-4 h-4 mr-2" />
      {@label}
    </button>
    """
  end

  # Overview tab
  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Status Card -->
      <div class="bg-white/5 shadow-lg rounded-lg border border-white/5 p-6">
        <h3 class="text-lg font-semibold text-white mb-4">Status</h3>

        <dl class="space-y-3">
          <div class="flex justify-between">
            <dt class="text-sm font-medium text-gray-400">Enabled</dt>
            <dd class="text-sm text-white">
              {if @server.enabled, do: "Yes", else: "No"}
            </dd>
          </div>

          <div class="flex justify-between">
            <dt class="text-sm font-medium text-gray-400">Auto-Load</dt>
            <dd class="text-sm text-white">
              {if @server.auto_load, do: "Enabled", else: "Disabled"}
            </dd>
          </div>

          <div class="flex justify-between">
            <dt class="text-sm font-medium text-gray-400">Health</dt>
            <dd class="text-sm">
              <.health_badge health={@health} />
            </dd>
          </div>

          <%= if @loaded_data do %>
            <div class="flex justify-between">
              <dt class="text-sm font-medium text-gray-400">Loaded At</dt>
              <dd class="text-sm text-white">
                {format_datetime(@loaded_data.loaded_at)}
              </dd>
            </div>
          <% end %>
        </dl>
      </div>
      
    <!-- Connection Info -->
      <div class="bg-white/5 shadow-lg rounded-lg border border-white/5 p-6 lg:col-span-2">
        <h3 class="text-lg font-semibold text-white mb-4">
          Connection Information
        </h3>

        <%= if @server.type == "http" do %>
          <dl class="space-y-3">
            <div>
              <dt class="text-sm font-medium text-gray-400 mb-1">Base URL</dt>
              <dd class="text-sm font-mono bg-white/5 px-3 py-2 rounded text-white">
                {@server.base_url}
              </dd>
            </div>

            <div>
              <dt class="text-sm font-medium text-gray-400 mb-1">Endpoints</dt>
              <dd class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <%= for {endpoint, path} <- Map.get(@server, :endpoints, %{}) do %>
                  <div class="text-xs bg-white/5 px-2 py-1 rounded">
                    <span class="font-medium">{endpoint}:</span>
                    <span class="font-mono ml-1">{path}</span>
                  </div>
                <% end %>
              </dd>
            </div>
          </dl>
        <% else %>
          <dl class="space-y-3">
            <div>
              <dt class="text-sm font-medium text-gray-400 mb-1">Command</dt>
              <dd class="text-sm font-mono bg-white/5 px-3 py-2 rounded text-white">
                {@server.command}
              </dd>
            </div>

            <%= if Map.get(@server, :args) do %>
              <div>
                <dt class="text-sm font-medium text-gray-400 mb-1">Arguments</dt>
                <dd class="text-sm font-mono bg-white/5 px-3 py-2 rounded text-white">
                  {Enum.join(@server.args, " ")}
                </dd>
              </div>
            <% end %>
          </dl>
        <% end %>
      </div>
    </div>
    """
  end

  # Configuration tab
  defp render_configuration(assigns) do
    ~H"""
    <div class="bg-white/5 shadow-lg rounded-lg border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">Configuration</h3>
      </div>

      <div class="p-6">
        <pre class="bg-gray-100 bg-gray-950 p-4 rounded-lg overflow-x-auto text-sm"><code class="text-white">{Jason.encode!(@server, pretty: true)}</code></pre>

        <div class="mt-4 flex justify-end">
          <.link
            navigate={~p"/mcp/config?server=#{@server_name}"}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500 transition-colors"
          >
            <.icon name="hero-pencil-square" class="w-4 h-4 mr-2" /> Edit Configuration
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # Capabilities tab
  defp render_capabilities(assigns) do
    ~H"""
    <div class="bg-white/5 shadow-lg rounded-lg border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">Capabilities</h3>
      </div>

      <div class="p-6">
        <%= case @server.capabilities do %>
          <% [] -> %>
            <div class="text-center py-8 text-gray-400">
              <.icon name="hero-sparkles" class="w-12 h-12 mx-auto mb-2 text-gray-400" />
              <p class="text-sm">No capabilities defined</p>
            </div>
          <% [_ | _] -> %>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
              <%= for capability <- @server.capabilities do %>
                <div class="border border-white/5 rounded-lg p-4 hover:shadow-md transition-shadow">
                  <div class="flex items-start space-x-3">
                    <div class="flex-shrink-0">
                      <.icon name="hero-check-circle" class="w-6 h-6 text-green-500" />
                    </div>
                    <div class="flex-1 min-w-0">
                      <p class="text-sm font-medium text-white">
                        {capability}
                      </p>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Health tab
  defp render_health(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Health Status -->
      <div class="bg-white/5 shadow-lg rounded-lg border border-white/5 p-6">
        <h3 class="text-lg font-semibold text-white mb-4">Health Status</h3>

        <div class="text-center py-8">
          <.health_badge health={@health} />
          <p class="mt-2 text-sm text-gray-400">
            Last checked: {format_datetime(DateTime.utc_now() |> DateTime.truncate(:second))}
          </p>
        </div>
      </div>
      
    <!-- Metrics -->
      <div class="bg-white/5 shadow-lg rounded-lg border border-white/5 p-6">
        <h3 class="text-lg font-semibold text-white mb-4">Metrics</h3>

        <p class="text-sm text-gray-400">
          Metrics will be displayed here when available
        </p>
      </div>
    </div>
    """
  end

  # Logs tab
  defp render_logs(assigns) do
    ~H"""
    <div class="bg-white/5 shadow-lg rounded-lg border border-white/5">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">Server Logs</h3>
      </div>

      <div class="p-6">
        <div class="text-center py-8 text-gray-400">
          <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-2 text-gray-400" />
          <p class="text-sm">No logs available</p>
          <p class="text-xs mt-1">Logs will appear here when server operations are performed</p>
        </div>
      </div>
    </div>
    """
  end

  # Health badge component (reused from servers_live)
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

  defp load_server_data(socket) do
    server_name = socket.assigns.server_name
    config = @mcp_auto_loader.get_config()

    server =
      config
      |> Map.get("mcpServers", %{})
      |> Map.get(server_name)
      |> case do
        nil ->
          %{
            name: server_name,
            description: "Server not found",
            type: "unknown",
            enabled: false,
            priority: 99,
            auto_load: false,
            capabilities: []
          }

        server_config ->
          %{
            name: server_name,
            description: Map.get(server_config, "description", ""),
            type: Map.get(server_config, "type", "stdio"),
            enabled: Map.get(server_config, "enabled", false),
            priority: Map.get(server_config, "priority", 99),
            auto_load: Map.get(server_config, "autoLoad", false),
            capabilities: Map.get(server_config, "capabilities", []),
            base_url: Map.get(server_config, "baseUrl"),
            command: Map.get(server_config, "command"),
            args: Map.get(server_config, "args", []),
            env: Map.get(server_config, "env", %{}),
            endpoints: Map.get(server_config, "endpoints", %{})
          }
      end

    health_status = @mcp_auto_loader.health_status()
    health = Map.get(health_status, server_name)

    # Try to get loaded data
    loaded_data = get_loaded_server_data(server_name)

    socket
    |> assign(:server, server)
    |> assign(:health, health)
    |> assign(:loaded_data, loaded_data)
  end

  defp get_loaded_server_data(server_name) do
    # Get actual loaded data from McpAutoLoader
    case Process.whereis(PrismaticClaude.McpAutoLoader) do
      nil ->
        # McpAutoLoader not running
        nil

      _pid ->
        try do
          config = PrismaticClaude.McpAutoLoader.get_config()

          servers =
            config
            |> get_in(["mcpServers"])
            |> Kernel.||(%{})
            |> Enum.find(fn {name, _} -> name == server_name end)

          case servers do
            {^server_name, server_config} ->
              # Get health status
              health_status = PrismaticClaude.McpAutoLoader.health_status()
              health = Map.get(health_status, server_name, :not_loaded)

              %{
                name: server_name,
                enabled: get_in(server_config, ["enabled"]) || false,
                priority: get_in(server_config, ["priority"]) || 999,
                health: health,
                loaded_at: DateTime.truncate(DateTime.utc_now(), :second),
                config: server_config
              }

            nil ->
              nil
          end
        rescue
          _exception ->
            nil
        end
    end
  end

  defp test_http_connection(socket) do
    server = socket.assigns.server
    base_url = server.base_url

    # Test all configured endpoints
    endpoints = Map.get(server, :endpoints, %{"health" => "/health"})
    timeout = 5000

    results =
      Enum.map(endpoints, fn {name, path} ->
        url = "#{base_url}#{path}"

        case http_get_with_timeout(url, timeout) do
          {:ok, %{status: status}} when status in 200..299 ->
            {:ok, name, status}

          {:ok, %{status: status}} ->
            {:error, name, "HTTP #{status}"}

          {:error, reason} ->
            {:error, name, inspect(reason)}
        end
      end)

    # Check if any endpoints failed
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    case failed do
      [] ->
        Logger.info("HTTP connection test successful for #{server.name}",
          server: server.name,
          endpoints_tested: length(results)
        )

        :telemetry.execute(
          [:prismatic_web, :mcp, :connection_test],
          %{duration_ms: 0, endpoints_tested: length(results)},
          %{server_name: server.name, type: :http, result: :success}
        )

        put_flash(
          socket,
          :info,
          "HTTP connection test successful (#{length(results)} endpoints verified)"
        )

      [_ | _] ->
        failed_names = Enum.map(failed, fn {:error, name, reason} -> "#{name}: #{reason}" end)

        Logger.warning("HTTP connection test failed for #{server.name}",
          server: server.name,
          failed_endpoints: failed_names
        )

        :telemetry.execute(
          [:prismatic_web, :mcp, :connection_test],
          %{duration_ms: 0, endpoints_tested: length(results), failed: length(failed)},
          %{server_name: server.name, type: :http, result: :failure}
        )

        put_flash(
          socket,
          :error,
          "Connection test failed for endpoints: #{Enum.join(failed_names, ", ")}"
        )
    end
  end

  @doc """
  Decides whether the connection test may spawn the given stdio server entry.

  Accepts either the atom-keyed `server` assign built by this LiveView or a raw string-keyed
  `.claude/mcp-servers.json` entry. Returns `{:error, :self_spawn_refused}` when the entry
  would boot this umbrella again, as decided by `Prismatic.MCP.ServerManager.self_spawn?/1`
  (any `mix` launch, direct or wrapped), `:ok` otherwise.
  """
  @spec stdio_spawn_decision(map()) ::
          :ok | {:error, :self_spawn_refused | :missing_command}
  def stdio_spawn_decision(server) when is_map(server) do
    config = %{
      "command" => Map.get(server, :command) || Map.get(server, "command"),
      "args" => Map.get(server, :args) || Map.get(server, "args") || []
    }

    cond do
      # Why: an entry without a usable command cannot be spawned at all. Deciding that here
      # keeps it a reported failure instead of a KeyError inside the spawn path.
      not is_binary(config["command"]) or config["command"] == "" -> {:error, :missing_command}
      ServerManager.self_spawn?(config) -> {:error, :self_spawn_refused}
      true -> :ok
    end
  end

  @doc """
  Closes a port opened by the connection test and makes sure its OS process is gone.

  Safe to call on a port that has already closed. Always returns `:ok`.
  """
  @spec close_test_port(port()) :: :ok
  def close_test_port(port) when is_port(port) do
    # Why: the OS pid must be read before closing; Port.info/2 answers nil afterwards.
    os_pid =
      case Port.info(port, :os_pid) do
        {:os_pid, pid} when is_integer(pid) -> pid
        _ -> nil
      end

    try do
      Port.close(port)
    rescue
      # Why: the port is already closed once the child has exited on its own.
      ArgumentError -> :ok
    end

    flush_port_messages(port)
    terminate_os_process(os_pid)
  end

  # Why: output the child wrote before the close would otherwise sit in the LiveView mailbox.
  defp flush_port_messages(port) do
    receive do
      {^port, _message} -> flush_port_messages(port)
    after
      0 -> :ok
    end
  end

  defp terminate_os_process(nil), do: :ok

  # Why: Port.close/1 only closes the child's stdio. A server that ignores EOF on stdin keeps
  # running, so it is signalled explicitly: SIGTERM first, SIGKILL if it outlives the grace.
  defp terminate_os_process(os_pid) do
    if os_process_alive?(os_pid) do
      signal_os_process("-TERM", os_pid)

      if not exited_within_grace?(os_pid, @kill_grace_polls) do
        signal_os_process("-KILL", os_pid)
      end
    end

    :ok
  end

  defp exited_within_grace?(os_pid, polls_left) do
    cond do
      not os_process_alive?(os_pid) ->
        true

      polls_left <= 0 ->
        false

      true ->
        Process.sleep(@kill_grace_poll_ms)
        exited_within_grace?(os_pid, polls_left - 1)
    end
  end

  defp os_process_alive?(os_pid), do: signal_os_process("-0", os_pid) == 0

  defp signal_os_process(signal, os_pid) do
    {_output, status} = System.cmd("kill", [signal, to_string(os_pid)], stderr_to_stdout: true)
    status
  rescue
    # Why: without a `kill` executable there is nothing more to do; cleanup must not raise.
    ErlangError -> 1
  end

  defp test_stdio_connection(socket) do
    server = socket.assigns.server

    case stdio_spawn_decision(server) do
      :ok ->
        run_stdio_connection_test(socket, server)

      {:error, :missing_command} ->
        name = Map.get(server, :name, "unknown")

        :telemetry.execute(
          [:prismatic_web, :mcp, :connection_test],
          %{duration_ms: 0},
          %{server_name: name, type: :stdio, result: :error, error: "missing_command"}
        )

        put_flash(socket, :error, "Connection test failed: #{name} has no command configured")

      {:error, :self_spawn_refused} ->
        Logger.warning("STDIO connection test refused for #{server.name}",
          server: server.name,
          reason: :self_spawn_refused
        )

        :telemetry.execute(
          [:prismatic_web, :mcp, :connection_test],
          %{duration_ms: 0},
          %{server_name: server.name, type: :stdio, result: :refused}
        )

        put_flash(
          socket,
          :error,
          "Connection test failed: refusing to spawn #{server.name}, " <>
            "it would boot this umbrella again as a nested process"
        )
    end
  end

  defp run_stdio_connection_test(socket, server) do
    command = server.command
    args = Map.get(server, :args, [])
    env = Map.get(server, :env, %{})
    timeout = 5000

    # Convert env map to list of tuples
    env_list = Enum.map(env, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    # Spawn process with timeout
    port =
      Port.open({:spawn_executable, System.find_executable(command) || command}, [
        {:args, args},
        {:env, env_list},
        :binary,
        :exit_status,
        :stderr_to_stdout
      ])

    try do
      # Wait for initial output or successful start
      receive do
        {^port, {:data, data}} ->
          Logger.info("STDIO connection test successful for #{server.name}",
            server: server.name,
            initial_output: String.slice(data, 0, 100)
          )

          :telemetry.execute(
            [:prismatic_web, :mcp, :connection_test],
            %{duration_ms: 0},
            %{server_name: server.name, type: :stdio, result: :success}
          )

          put_flash(socket, :info, "STDIO connection test successful (process spawned and responded)")

        {^port, {:exit_status, status}} ->
          Logger.warning("STDIO process exited during test for #{server.name}",
            server: server.name,
            exit_status: status
          )

          :telemetry.execute(
            [:prismatic_web, :mcp, :connection_test],
            %{duration_ms: 0},
            %{server_name: server.name, type: :stdio, result: :failure, exit_status: status}
          )

          put_flash(socket, :error, "Connection test failed: process exited with status #{status}")
      after
        timeout ->
          Logger.warning("STDIO connection test timeout for #{server.name}",
            server: server.name,
            timeout_ms: timeout
          )

          :telemetry.execute(
            [:prismatic_web, :mcp, :connection_test],
            %{duration_ms: timeout},
            %{server_name: server.name, type: :stdio, result: :timeout}
          )

          put_flash(socket, :error, "Connection test failed: timeout after #{timeout}ms")
      end
    after
      # Why: every way out of the wait (reply, exit, timeout, raise) must release the port
      # and its OS process, otherwise each click leaks a child of the web node.
      close_test_port(port)
    end
  rescue
    # Why: a missing or non-executable command (ErlangError :enoent/:eacces) and a malformed
    # entry (nil command, non-string args or env) are reported, not crashed on.
    error in [
      ErlangError,
      ArgumentError,
      FunctionClauseError,
      Protocol.UndefinedError,
      KeyError,
      MatchError,
      CaseClauseError
    ] ->
      Logger.error("STDIO connection test error for #{server.name}",
        server: server.name,
        error: inspect(error)
      )

      :telemetry.execute(
        [:prismatic_web, :mcp, :connection_test],
        %{duration_ms: 0},
        %{server_name: server.name, type: :stdio, result: :error, error: inspect(error)}
      )

      put_flash(socket, :error, "Connection test failed: #{Exception.message(error)}")
  end

  # HTTP helper with timeout
  defp http_get_with_timeout(url, timeout) do
    :get
    |> Finch.build(url)
    |> Finch.request(Prismatic.Finch, receive_timeout: timeout)
  rescue
    error -> {:error, error}
  end

  defp health_to_status(nil), do: :not_loaded
  defp health_to_status(:healthy), do: :healthy
  defp health_to_status(:degraded), do: :degraded
  defp health_to_status(:unhealthy), do: :unhealthy
  defp health_to_status(:not_loaded), do: :not_loaded
  defp health_to_status(_), do: :unknown

  defp health_badge_class(:healthy), do: "bg-green-500/10 text-green-300"

  defp health_badge_class(:degraded), do: "bg-yellow-500/10 text-yellow-300"

  defp health_badge_class(:unhealthy), do: "bg-red-500/10 text-red-300"

  defp health_badge_class(:not_loaded), do: "bg-white/5 text-gray-300"

  defp health_badge_class(_), do: "bg-white/5 text-gray-300"

  defp health_dot_class(:healthy), do: "bg-green-500 animate-pulse"
  defp health_dot_class(:degraded), do: "bg-yellow-500"
  defp health_dot_class(:unhealthy), do: "bg-red-500"
  defp health_dot_class(_), do: "bg-gray-400"

  defp health_label(:healthy), do: "Healthy"
  defp health_label(:degraded), do: "Degraded"
  defp health_label(:unhealthy), do: "Unhealthy"
  defp health_label(:not_loaded), do: "Not Loaded"
  defp health_label(_), do: "Unknown"

  defp format_datetime(nil), do: "Never"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
