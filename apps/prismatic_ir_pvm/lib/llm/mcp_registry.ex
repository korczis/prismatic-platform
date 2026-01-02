defmodule LLM.MCPRegistry do
  @moduledoc """
  Registry of available MCP servers and their capabilities.

  The registry is a GenServer that loads MCP server configurations from
  `.claude/mcp-servers.json` at startup and provides lookup services for
  the MCP integration layer.

  ## Features

  - Loads server configurations from JSON file
  - Provides O(1) lookup by server name
  - Lists all available servers
  - Validates server configurations
  - Filters by enabled/priority status

  ## Configuration Format

  The MCP servers configuration file should follow this structure:

      {
        "mcpServers": {
          "prismatic-mcp": {
            "description": "Prismatic Platform Internal MCP Server",
            "type": "http",
            "enabled": true,
            "priority": 1,
            "baseUrl": "http://localhost:4000/api/mcp",
            "endpoints": {...},
            "auth": {...},
            "capabilities": [...]
          }
        }
      }

  ## Usage

      # Start the registry (usually done by application supervisor)
      {:ok, _pid} = LLM.MCPRegistry.start_link([])

      # Lookup a server
      {:ok, config} = LLM.MCPRegistry.lookup("prismatic-mcp")

      # List all servers
      servers = LLM.MCPRegistry.list_servers()

      # Get enabled servers only
      enabled = LLM.MCPRegistry.list_enabled_servers()
  """

  use GenServer
  require Logger

  @config_path "../../.claude/mcp-servers.json"

  # Client API

  @doc """
  Starts the MCP Registry GenServer.

  ## Options
  - `:config_path` - Path to MCP servers JSON file (default: `.claude/mcp-servers.json`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> LLM.MCPRegistry.start_link(arg_1)
    result

    iex> LLM.MCPRegistry.start_link(arg_2)
    result

    iex> LLM.MCPRegistry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Lookup MCP server configuration by name.

  Returns the full configuration map for the specified server.

  ## Examples

      # Lookup existing server
      LLM.MCPRegistry.lookup("prismatic-mcp")
      # => {:ok, %{"description" => "...", "type" => "http", "enabled" => true}}

      # Lookup nonexistent server
      LLM.MCPRegistry.lookup("nonexistent-server")
      # => :error
  """
  @spec lookup(String.t()) :: {:ok, map()} | :error
  @doc """
  Executes lookup.

    iex> LLM.MCPRegistry.lookup("name_1")
    result

    iex> LLM.MCPRegistry.lookup("name_2")
    result

    iex> LLM.MCPRegistry.lookup("name_3")
    result
  """
  def lookup(server_name) do
    GenServer.call(__MODULE__, {:lookup, server_name}, 30_000)
  end

  @doc """
  List all available MCP server names.

  Returns a list of all server names configured in the registry,
  regardless of enabled status.

  ## Examples

      iex> LLM.MCPRegistry.list_servers()
      ["prismatic-mcp", "context7", "github", "postgres", ...]
  """
  @spec list_servers() :: [String.t()]
  def list_servers do
    GenServer.call(__MODULE__, :list_servers, 30_000)
  end

  @doc """
  List only enabled MCP servers.

  Returns a list of server names that have `enabled: true` in their configuration.

  ## Examples

      iex> LLM.MCPRegistry.list_enabled_servers()
      ["prismatic-mcp", "context7", "github", ...]
  """
  @spec list_enabled_servers() :: [String.t()]
  def list_enabled_servers do
    GenServer.call(__MODULE__, :list_enabled_servers, 30_000)
  end

  @doc """
  Get servers sorted by priority.

  Returns list of {name, config} tuples sorted by priority (lower number = higher priority).

  ## Examples

      iex> LLM.MCPRegistry.list_by_priority()
      [
        {"prismatic-mcp", %{"priority" => 1, ...}},
        {"context7", %{"priority" => 2, ...}},
        ...
      ]
  """
  @spec list_by_priority() :: [{String.t(), map()}]
  def list_by_priority do
    GenServer.call(__MODULE__, :list_by_priority, 30_000)
  end

  @doc """
  Get registry statistics.

  Returns a map with counts and metadata about the registry state.

  ## Examples

      iex> LLM.MCPRegistry.stats()
      %{
        total_servers: 20,
        enabled_servers: 15,
        disabled_servers: 5,
        http_servers: 5,
        stdio_servers: 15,
        loaded_at: ~U[2025-11-14 12:00:00Z]
      }
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Reload server configurations from file.

  Useful for development when the config file is updated without restarting the application.

  ## Examples

      iex> LLM.MCPRegistry.reload()
      :ok
  """
  @spec reload() :: :ok
  def reload do
    GenServer.call(__MODULE__, :reload, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> LLM.MCPRegistry.init([])
    result

    iex> LLM.MCPRegistry.init([])
    result

    iex> LLM.MCPRegistry.init([])
    result
  """
  def init(opts) do
    config_path = Keyword.get(opts, :config_path, @config_path)
    servers = load_mcp_servers(config_path)

    state = %{
      servers: servers,
      config_path: config_path,
      loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("MCP Registry initialized with #{map_size(servers)} servers")

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, server_name}, _from, state) do
    result = Map.get(state.servers, server_name)
    reply = if result, do: {:ok, result}, else: :error
    {:reply, reply, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> LLM.MCPRegistry.handle_call(arg_1, arg_1, %{})
    result

    iex> LLM.MCPRegistry.handle_call(arg_2, arg_2, %{})
    result

    iex> LLM.MCPRegistry.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:list_servers, _from, state) do
    servers = Map.keys(state.servers)
    {:reply, servers, state}
  end

  @impl true
  def handle_call(:list_enabled_servers, _from, state) do
    enabled =
      state.servers
      |> Enum.filter(fn {_name, config} -> Map.get(config, "enabled", false) end)
      |> Enum.map(fn {name, _config} -> name end)

    {:reply, enabled, state}
  end

  @impl true
  def handle_call(:list_by_priority, _from, state) do
    sorted =
      state.servers
      |> Enum.map(fn {name, config} -> {name, config, Map.get(config, "priority", 999)} end)
      |> Enum.sort_by(fn {_name, _config, priority} -> priority end)
      |> Enum.map(fn {name, config, _priority} -> {name, config} end)

    {:reply, sorted, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    total = map_size(state.servers)

    enabled =
      state.servers
      |> Enum.count(fn {_name, config} -> Map.get(config, "enabled", false) end)

    http_count =
      state.servers
      |> Enum.count(fn {_name, config} -> Map.get(config, "type") == "http" end)

    stdio_count =
      state.servers
      |> Enum.count(fn {_name, config} -> Map.get(config, "type") == "stdio" end)

    stats = %{
      total_servers: total,
      enabled_servers: enabled,
      disabled_servers: total - enabled,
      http_servers: http_count,
      stdio_servers: stdio_count,
      loaded_at: state.loaded_at
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reload, _from, state) do
    servers = load_mcp_servers(state.config_path)

    new_state = %{state | servers: servers, loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)}

    Logger.info("MCP Registry reloaded with #{map_size(servers)} servers")

    {:reply, :ok, new_state}
  end

  # Private Helpers

  # Load MCP servers from configuration file
  defp load_mcp_servers(config_path) do
    full_path = resolve_config_path(config_path)

    Logger.debug("Loading MCP servers from: #{full_path}")

    case File.read(full_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, config} ->
            parse_mcp_config(config)

          {:error, reason} ->
            Logger.warning("Failed to parse MCP servers config: #{inspect(reason)}")
            %{}
        end

      {:error, reason} ->
        Logger.warning("MCP servers config not found at #{full_path}: #{inspect(reason)}")
        %{}
    end
  end

  # Resolve config path relative to this file
  defp resolve_config_path(path) do
    cond do
      # Absolute path
      String.starts_with?(path, "/") ->
        path

      # Relative path starting with ../
      String.starts_with?(path, "../") ->
        # Resolve relative to lib/llm/ directory
        __DIR__
        |> Path.join(path)
        |> Path.expand()

      # Relative path
      true ->
        File.cwd!()
        |> Path.join(path)
        |> Path.expand()
    end
  end

  # Parse MCP configuration JSON
  defp parse_mcp_config(%{"mcpServers" => servers}) when is_map(servers) do
    # Return the servers map directly
    # Keys are server names, values are configuration maps
    servers
  end

  defp parse_mcp_config(_config) do
    Logger.warning("Invalid MCP config format: missing 'mcpServers' key")
    %{}
  end
end
