defmodule PrismaticClaude.McpAutoLoader do
  @moduledoc """
  MCP Auto-Loader - Automatic Model Context Protocol Server Loading & Management

  ## Features
  - Automatic server discovery from .claude/mcp-servers.json
  - Priority-based loading order
  - Health monitoring and auto-recovery
  - Environment variable validation
  - Retry logic with exponential backoff
  - Real-time status reporting via telemetry

  ## Usage

      # Auto-load all enabled servers
      PrismaticClaude.McpAutoLoader.load_all()

      # Load specific server
      PrismaticClaude.McpAutoLoader.load_server("context7")

      # Get health status
      PrismaticClaude.McpAutoLoader.health_status()

      # Enable/disable server
      PrismaticClaude.McpAutoLoader.toggle_server("slack", false)
  """

  use GenServer

  require Logger

  @config_path ".claude/mcp-servers.json"
  # 30 seconds
  @health_check_interval 30_000
  @retry_max_attempts 3
  # 1 second
  @retry_backoff_base 1000

  ## Client API

  @doc "Start the MCP Auto-Loader GenServer"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load all enabled MCP servers in priority order.

  ## Options
  - `:force` - Reload servers even if already loaded (default: false)
  - `:async` - Load servers asynchronously (default: true)

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.load_all()
      {:ok, [%{server: "prismatic-mcp", status: :loaded}, ...]}

      iex> PrismaticClaude.McpAutoLoader.load_all(force: true)
      {:ok, [%{server: "context7", status: :reloaded}, ...]}
  """
  @spec load_all(term()) :: term()
  def load_all(opts \\ []) do
    GenServer.call(__MODULE__, {:load_all, opts}, 60_000)
  end

  @doc """
  Load a specific MCP server by name.

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.load_server("context7")
      {:ok, %{server: "context7", status: :loaded, capabilities: [...]}}

      iex> PrismaticClaude.McpAutoLoader.load_server("invalid-server")
      {:error, :server_not_found}
  """
  @spec load_server(term()) :: term()
  def load_server(server_name) do
    GenServer.call(__MODULE__, {:load_server, server_name}, 30_000)
  end

  @doc """
  Get health status of all loaded MCP servers.

  Returns a map with server statuses:
  - `:healthy` - Server is responding
  - `:degraded` - Server responding slowly
  - `:unhealthy` - Server not responding
  - `:not_loaded` - Server not loaded

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.health_status()
      %{
        "prismatic-mcp" => :healthy,
        "context7" => :healthy,
        "github" => :not_loaded
      }
  """
  @spec health_status() :: term()
  def health_status do
    GenServer.call(__MODULE__, :health_status, 30_000)
  end

  @doc """
  Toggle a server on/off.

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.toggle_server("slack", false)
      {:ok, :disabled}

      iex> PrismaticClaude.McpAutoLoader.toggle_server("context7", true)
      {:ok, :enabled}
  """
  @spec toggle_server(term(), term()) :: term()
  def toggle_server(server_name, enabled) do
    GenServer.call(__MODULE__, {:toggle_server, server_name, enabled}, 30_000)
  end

  @doc "Reload configuration from .claude/mcp-servers.json"
  @spec reload_config() :: term()
  def reload_config do
    GenServer.call(__MODULE__, :reload_config, 30_000)
  end

  @doc "Get current configuration"
  @spec get_config() :: {:ok, term()} | {:error, term()}
  def get_config do
    GenServer.call(__MODULE__, :get_config, 30_000)
  end

  @doc "Get list of currently loaded servers"
  @spec get_loaded_servers() :: [map()]
  def get_loaded_servers do
    GenServer.call(__MODULE__, :get_loaded_servers, 30_000)
  end

  @doc """
  Manually check for and cleanup duplicate MCP server processes.

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.cleanup_duplicates()
      {:ok, %{cleaned: ["context7"], summary: %{total_duplicates: 2, servers_affected: 1}}}

      iex> PrismaticClaude.McpAutoLoader.cleanup_duplicates("context7")
      {:ok, %{server: "context7", duplicates_cleaned: 2}}
  """
  @spec cleanup_duplicates(String.t() | nil) :: {:ok, map()} | {:error, term()}
  def cleanup_duplicates(server_name \\ nil) do
    # The OS-level work (pgrep/ps/kill + graceful-termination sleep) runs in the
    # caller process, not inside a GenServer callback — a multi-second cleanup
    # must never block the loader's mailbox (health checks, load requests).
    case fetch_config() do
      {:ok, config} -> do_cleanup_duplicates(config, server_name)
      {:error, _reason} = error -> error
    end
  end

  @doc """
  Get diagnostic information about MCP server processes.

  ## Examples

      iex> PrismaticClaude.McpAutoLoader.diagnostics()
      {:ok, %{
        "context7" => %{running_processes: 2, config_sources: ["project", "external_plugin"]},
        "github" => %{running_processes: 1, config_sources: ["project"]}
      }}
  """
  @spec diagnostics() :: {:ok, map()} | {:error, term()}
  def diagnostics do
    # pgrep-based process counting runs in the caller process; the GenServer
    # only supplies the configuration snapshot.
    case fetch_config() do
      {:ok, config} -> {:ok, build_process_diagnostics(config)}
      {:error, _reason} = error -> error
    end
  end

  # Fetches the loader's config snapshot, degrading to {:error, reason} if the
  # GenServer is unavailable (e.g. not started) instead of crashing the caller.
  @spec fetch_config() :: {:ok, map()} | {:error, term()}
  defp fetch_config do
    {:ok, GenServer.call(__MODULE__, :get_config, 30_000)}
  catch
    :exit, reason -> {:error, reason}
  end

  ## Server Callbacks

  @doc """
  Initializes the McpAutoLoader GenServer.
  """
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl GenServer
  def init(_opts) do
    Logger.info("[McpAutoLoader] Starting MCP Auto-Loader...")

    # Load configuration
    config = load_configuration()

    # Schedule health checks only if enabled
    mcp_enabled = Application.get_env(:prismatic, :mcp, []) |> Keyword.get(:enabled, true)
    if mcp_enabled, do: schedule_health_check()

    # Auto-load servers on startup if enabled and not disabled by app config
    mcp_enabled = Application.get_env(:prismatic, :mcp, []) |> Keyword.get(:enabled, true)

    if mcp_enabled && get_in(config, ["policy", "autoLoadOnStartup"]) do
      send(self(), :auto_load_all)
    end

    state = %{
      config: config,
      loaded_servers: %{},
      health_status: %{},
      retry_count: %{}
    }

    {:ok, state}
  end

  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:load_all, opts}, _from, state) do
    force = Keyword.get(opts, :force, false)
    async = Keyword.get(opts, :async, true)

    servers =
      get_enabled_servers(state.config)
      |> Enum.sort_by(& &1["priority"])

    results =
      if async do
        load_servers_async(servers, state, force)
      else
        load_servers_sync(servers, state, force)
      end

    new_loaded =
      Enum.reduce(results, state.loaded_servers, fn
        {server_name, {:ok, data}}, acc -> Map.put(acc, server_name, data)
        {_server_name, {:error, _}}, acc -> acc
      end)

    emit_telemetry(:servers_loaded, %{count: map_size(new_loaded)})

    {:reply, {:ok, results}, %{state | loaded_servers: new_loaded}}
  end

  @impl true
  def handle_call({:load_server, server_name}, _from, state) do
    case find_server_config(state.config, server_name) do
      nil ->
        {:reply, {:error, :server_not_found}, state}

      server_config ->
        result = load_single_server(server_name, server_config, state, false)

        new_state =
          case result do
            {:ok, data} ->
              %{state | loaded_servers: Map.put(state.loaded_servers, server_name, data)}

            {:error, _} ->
              state
          end

        {:reply, result, new_state}
    end
  end

  @impl true
  @doc """
  Handles the `:health_status` call, replying with the current health map.
  """
  def handle_call(:health_status, _from, state) do
    {:reply, state.health_status, state}
  end

  @impl true
  def handle_call({:toggle_server, server_name, enabled}, _from, state) do
    case update_server_enabled(state.config, server_name, enabled) do
      {:ok, new_config} ->
        # Save config
        save_configuration(new_config)

        # Reload if disabling and currently loaded
        new_state =
          if !enabled && Map.has_key?(state.loaded_servers, server_name) do
            unload_server(server_name, state)
          else
            %{state | config: new_config}
          end

        status = if enabled, do: :enabled, else: :disabled
        {:reply, {:ok, status}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:reload_config, _from, state) do
    new_config = load_configuration()
    {:reply, {:ok, new_config}, %{state | config: new_config}}
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl true
  def handle_call(:get_loaded_servers, _from, state) do
    servers = Map.values(state.loaded_servers)
    {:reply, servers, state}
  end

  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  @doc """
  Handles the `:auto_load_all` message by kicking off an async load of all
  enabled servers.
  """
  def handle_info(:auto_load_all, state) do
    Logger.info("[McpAutoLoader] Auto-loading enabled MCP servers...")
    send(self(), {:load_all, []})
    {:noreply, state}
  end

  @impl true
  def handle_info({:load_all, opts}, state) do
    # Handle async load_all request
    force = Keyword.get(opts, :force, false)

    servers =
      get_enabled_servers(state.config)
      |> Enum.sort_by(& &1["priority"])

    results = load_servers_async(servers, state, force)

    new_loaded =
      Enum.reduce(results, state.loaded_servers, fn
        {server_name, {:ok, data}}, acc -> Map.put(acc, server_name, data)
        {_server_name, {:error, _}}, acc -> acc
      end)

    {:noreply, %{state | loaded_servers: new_loaded}}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_health = perform_health_checks(state.loaded_servers)

    # Auto-recover unhealthy servers
    recovered_state = auto_recover_unhealthy(new_health, state)

    schedule_health_check()

    {:noreply, %{recovered_state | health_status: new_health}}
  end

  ## Private Functions

  defp load_configuration do
    config_file = Path.join(File.cwd!(), @config_path)

    case File.read(config_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, config} ->
            Logger.info("[McpAutoLoader] Loaded configuration from #{@config_path}")
            config

          {:error, reason} ->
            Logger.error("[McpAutoLoader] Failed to parse JSON: #{inspect(reason)}")
            default_config()
        end

      {:error, reason} ->
        Logger.warning("[McpAutoLoader] Config file not found: #{inspect(reason)}, using defaults")
        default_config()
    end
  end

  defp save_configuration(config) do
    config_file = Path.join(File.cwd!(), @config_path)

    case Jason.encode(config, pretty: true) do
      {:ok, json} ->
        File.write(config_file, json)

      {:error, reason} ->
        Logger.error("[McpAutoLoader] Failed to save config: #{inspect(reason)}")
        {:error, :save_failed}
    end
  end

  defp default_config do
    %{
      "mcpServers" => %{},
      "policy" => %{
        "autoLoadOnStartup" => true,
        "loadOrder" => "priority",
        "failureMode" => "continue"
      }
    }
  end

  defp get_enabled_servers(config) do
    config
    |> Map.get("mcpServers", %{})
    |> Enum.filter(fn {_name, server_config} ->
      Map.get(server_config, "enabled", false) &&
        Map.get(server_config, "autoLoad", false)
    end)
    |> Enum.map(fn {name, server_config} ->
      Map.put(server_config, "name", name)
    end)
  end

  defp find_server_config(config, server_name) do
    config
    |> Map.get("mcpServers", %{})
    |> Map.get(server_name)
  end

  defp load_servers_async(servers, state, force) do
    servers
    |> Task.async_stream(
      fn server ->
        name = server["name"]
        {name, load_single_server(name, server, state, force)}
      end,
      max_concurrency: 5,
      timeout: 30_000
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, reason}
    end)
  end

  defp load_servers_sync(servers, state, force) do
    Enum.map(servers, fn server ->
      name = server["name"]
      {name, load_single_server(name, server, state, force)}
    end)
  end

  defp load_single_server(name, server_config, state, force) do
    # Check if already loaded
    if force && Map.has_key?(state.loaded_servers, name) do
      # Single-instance enforcement: check for duplicate processes
      case check_for_duplicate_processes(name, server_config) do
        {:duplicates_found, pids} ->
          Logger.warning("[McpAutoLoader] Found #{length(pids)} duplicate processes for '#{name}', cleaning up...")
          cleanup_duplicate_processes(name, pids)
          # Allow cleanup to complete
          :timer.sleep(1000)

        :no_duplicates ->
          :ok
      end

      # Validate environment variables
      case validate_env_vars(server_config) do
        :ok ->
          # Attempt to load with retry
          load_with_retry(name, server_config, state)

        {:error, missing_vars} ->
          Logger.debug("[McpAutoLoader] Server '#{name}' missing env vars: #{inspect(missing_vars)}")
          {:error, {:missing_env_vars, missing_vars}}
      end
    else
      {:ok, Map.get(state.loaded_servers, name)}
    end
  end

  defp validate_env_vars(server_config) do
    env_vars = Map.get(server_config, "env", %{})

    missing =
      env_vars
      |> Enum.filter(fn {_key, value} ->
        # Check for ${VAR} pattern
        case Regex.run(~r/\$\{([^}]+)\}/, value) do
          [_, var_name] -> System.get_env(var_name) == nil
          nil -> false
        end
      end)
      |> Enum.map(fn {_key, value} ->
        [_, var_name] = Regex.run(~r/\$\{([^}]+)\}/, value)
        var_name
      end)

    case missing do
      [] -> :ok
      vars -> {:error, vars}
    end
  end

  defp load_with_retry(name, server_config, state, attempt \\ 1) do
    Logger.info("[McpAutoLoader] Loading server '#{name}' (attempt #{attempt}/#{@retry_max_attempts})...")

    case do_load_server(name, server_config) do
      {:ok, data} ->
        Logger.info("[McpAutoLoader] ✓ Loaded server '#{name}'")
        emit_telemetry(:server_loaded, %{server: name, attempt: attempt})
        {:ok, data}

      {:error, reason} when attempt < @retry_max_attempts ->
        backoff = (@retry_backoff_base * :math.pow(2, attempt - 1)) |> round()
        Logger.debug("[McpAutoLoader] Failed to load '#{name}': #{inspect(reason)}, retrying in #{backoff}ms...")

        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          backoff -> load_with_retry(name, server_config, state, attempt + 1)
        end

      {:error, reason} ->
        Logger.debug(
          "[McpAutoLoader] Server '#{name}' not available after #{@retry_max_attempts} attempts: #{inspect(reason)}"
        )

        emit_telemetry(:server_failed, %{server: name, reason: reason})
        {:error, reason}
    end
  end

  defp do_load_server(name, server_config) do
    type = Map.get(server_config, "type", "stdio")

    # Pre-load duplicate check for stdio servers
    if type == "stdio" do
      case check_for_duplicate_processes(name, server_config) do
        {:duplicates_found, pids} ->
          Logger.warning("[McpAutoLoader] Pre-load duplicate cleanup for '#{name}' (#{length(pids)} processes)")
          cleanup_duplicate_processes(name, pids)
          :timer.sleep(1000)

        :no_duplicates ->
          :ok
      end
    end

    case type do
      "http" ->
        load_http_server(name, server_config)

      "stdio" ->
        load_stdio_server(name, server_config)

      other ->
        {:error, {:unsupported_type, other}}
    end
  end

  defp load_http_server(name, server_config) do
    base_url = Map.get(server_config, "baseUrl")
    health_endpoint = get_in(server_config, ["endpoints", "health"]) || "/health"
    url = "#{base_url}#{health_endpoint}"

    # Check server health using Finch
    Finch.build(:get, url)
    |> Finch.request(PrismaticClaude.Finch, receive_timeout: 5_000)
    |> case do
      {:ok, %Finch.Response{status: 200}} ->
        {:ok,
         %{
           server: name,
           type: :http,
           base_url: base_url,
           status: :loaded,
           loaded_at: DateTime.utc_now() |> DateTime.truncate(:second),
           capabilities: Map.get(server_config, "capabilities", [])
         }}

      {:ok, %Finch.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, {:connection_failed, reason}}
    end
  end

  defp load_stdio_server(name, server_config) do
    # For stdio servers, we just validate the command exists
    command = Map.get(server_config, "command")

    case System.find_executable(command) do
      nil ->
        {:error, {:command_not_found, command}}

      _path ->
        {:ok,
         %{
           server: name,
           type: :stdio,
           command: command,
           args: Map.get(server_config, "args", []),
           status: :loaded,
           loaded_at: DateTime.utc_now() |> DateTime.truncate(:second),
           capabilities: Map.get(server_config, "capabilities", [])
         }}
    end
  end

  defp perform_health_checks(loaded_servers) do
    loaded_servers
    |> Task.async_stream(
      fn {name, server_data} ->
        {name, check_server_health(server_data)}
      end,
      max_concurrency: 10,
      timeout: 10_000
    )
    |> Map.new(fn
      {:ok, {name, status}} -> {name, status}
      {:exit, _reason} -> {:timeout, :unhealthy}
    end)
  end

  # Why: ZERO — perform_health_checks/1 may pass `nil` server_data when a prior
  # load attempt failed but the server name persisted in state. Without this
  # nil clause the GenServer crashes (`{:badmap, nil}` on `nil.type`),
  # cascading Task.Supervisor terminations every 30s and starving the beam
  # scheduler. Treat nil as :unhealthy so auto-recovery can reload it.
  defp check_server_health(nil), do: :unhealthy

  defp check_server_health(server_data) when is_map(server_data) do
    case Map.get(server_data, :type) do
      :http ->
        check_http_health(server_data)

      :stdio ->
        # stdio servers are considered healthy if loaded
        :healthy

      _ ->
        :unknown
    end
  end

  defp check_server_health(_), do: :unknown

  defp check_http_health(server_data) do
    health_url = "#{server_data.base_url}/health"

    Finch.build(:get, health_url)
    |> Finch.request(PrismaticClaude.Finch, receive_timeout: 5_000)
    |> case do
      {:ok, %Finch.Response{status: 200}} -> :healthy
      {:ok, %Finch.Response{status: status}} when status >= 500 -> :unhealthy
      {:ok, _} -> :degraded
      {:error, _} -> :unhealthy
    end
  rescue
    _e in [ArgumentError, RuntimeError] ->
      # ZERO: typed rescue — Finch/URL build failures degrade to :unhealthy
      # instead of crashing the health sweep.
      :unhealthy
  end

  defp auto_recover_unhealthy(health_status, state) do
    health_status
    |> Enum.filter(fn {_name, status} -> status == :unhealthy end)
    |> Enum.reduce(state, fn {name, _status}, acc_state ->
      Logger.warning("[McpAutoLoader] Auto-recovering unhealthy server: #{name}")

      case find_server_config(acc_state.config, name) do
        nil ->
          acc_state

        server_config ->
          case load_single_server(name, server_config, acc_state, true) do
            {:ok, data} ->
              %{acc_state | loaded_servers: Map.put(acc_state.loaded_servers, name, data)}

            {:error, _} ->
              acc_state
          end
      end
    end)
  end

  defp unload_server(server_name, state) do
    Logger.info("[McpAutoLoader] Unloading server: #{server_name}")

    new_loaded = Map.delete(state.loaded_servers, server_name)
    new_health = Map.delete(state.health_status, server_name)

    %{state | loaded_servers: new_loaded, health_status: new_health}
  end

  defp update_server_enabled(config, server_name, enabled) do
    case get_in(config, ["mcpServers", server_name]) do
      nil ->
        {:error, :server_not_found}

      _server_config ->
        new_config = put_in(config, ["mcpServers", server_name, "enabled"], enabled)
        {:ok, new_config}
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_claude, :mcp_auto_loader, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  # Single-instance enforcement functions

  defp check_for_duplicate_processes(server_name, server_config) do
    case Map.get(server_config, "type", "stdio") do
      "stdio" ->
        check_duplicate_stdio_processes(server_name, server_config)

      "http" ->
        check_duplicate_http_processes(server_name, server_config)

      _ ->
        :no_duplicates
    end
  end

  defp check_duplicate_stdio_processes(server_name, server_config) do
    command = Map.get(server_config, "command", "")
    args = Map.get(server_config, "args", [])

    case duplicate_match_spec(command, args) do
      nil ->
        :no_duplicates

      {coarse_pattern, signatures} ->
        # pgrep gives a coarse candidate set; signatures then confirm each PID's
        # full command line really is this MCP server before it is eligible for
        # termination. Without this a stray `grep <package>` or log tail sharing
        # the substring could be killed (P0 — see issue #1787).
        pids =
          coarse_pattern
          |> pgrep_pids()
          |> Enum.reject(&(&1 == self_os_pid()))
          |> Enum.filter(&pid_is_mcp_server?(&1, signatures))

        if length(pids) > 1 do
          Logger.debug("[McpAutoLoader] Found #{length(pids)} confirmed processes for server '#{server_name}'")

          {:duplicates_found, pids}
        else
          :no_duplicates
        end
    end
  rescue
    error in [ArgumentError, ErlangError] ->
      # ZERO: typed rescue — pgrep/ps (System.cmd) or to_integer parse failures
      # surface as :no_duplicates rather than a silent catch-all.
      Logger.debug("[McpAutoLoader] Error checking for duplicate processes: #{inspect(error)}")
      :no_duplicates
  end

  # Returns `{coarse_pgrep_pattern, required_cmdline_substrings}` for a stdio
  # server, or nil when the command shape is unrecognised. The substrings must
  # ALL appear in a candidate PID's full command line for it to be treated as a
  # genuine instance of this server.
  defp duplicate_match_spec("npx", ["-y", package | _]) when is_binary(package) do
    {package, ["npx", package]}
  end

  defp duplicate_match_spec(cmd, _args) when is_binary(cmd) and cmd != "" do
    # Match on the full command path so basename collisions (e.g. another tool
    # also named "server") cannot be mistaken for this MCP process.
    {Path.basename(cmd), [cmd]}
  end

  defp duplicate_match_spec(_command, _args), do: nil

  defp pgrep_pids(pattern) do
    case System.cmd("pgrep", ["-f", pattern], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&String.to_integer/1)

      {_output, _exit_code} ->
        []
    end
  end

  # OS PID of the running BEAM, never a cleanup target.
  defp self_os_pid do
    String.to_integer(System.pid())
  end

  # Confirms a PID's full command line contains every required signature.
  defp pid_is_mcp_server?(pid, signatures) do
    case System.cmd("ps", ["-o", "command=", "-p", Integer.to_string(pid)], stderr_to_stdout: true) do
      {cmdline, 0} ->
        Enum.all?(signatures, &String.contains?(cmdline, &1))

      {_output, _exit_code} ->
        false
    end
  end

  defp check_duplicate_http_processes(_server_name, _server_config) do
    # For HTTP servers, we don't manage the processes directly
    :no_duplicates
  end

  defp cleanup_duplicate_processes(server_name, pids) when is_list(pids) do
    Logger.info("[McpAutoLoader] Cleaning up #{length(pids)} duplicate processes for '#{server_name}'")

    # Keep the genuinely oldest process (longest elapsed time), terminate the
    # rest. Ascending PID order does not reliably mean oldest (PID wraparound),
    # so order by `ps -o etimes=` instead.
    case sort_pids_oldest_first(pids) do
      [] ->
        :ok

      [_keep | duplicates] ->
        Enum.each(duplicates, fn pid ->
          Logger.debug("[McpAutoLoader] Terminating duplicate process PID #{pid} for '#{server_name}'")

          case System.cmd("kill", ["-TERM", Integer.to_string(pid)], stderr_to_stdout: true) do
            {_output, 0} ->
              Logger.debug("[McpAutoLoader] Successfully terminated PID #{pid}")

            {output, exit_code} ->
              Logger.debug("[McpAutoLoader] Failed to terminate PID #{pid}: #{output} (exit #{exit_code})")
          end
        end)

        # Give processes time to terminate gracefully
        :timer.sleep(2000)

        # Force-kill any remaining duplicates
        Enum.each(duplicates, fn pid ->
          case System.cmd("kill", ["-KILL", Integer.to_string(pid)], stderr_to_stdout: true) do
            {_output, 0} ->
              Logger.debug("[McpAutoLoader] Force-killed PID #{pid}")

            {_output, _} ->
              # Process likely already terminated
              :ok
          end
        end)
    end

    emit_telemetry(:duplicate_cleanup, %{
      server: server_name,
      duplicates_cleaned: length(pids) - 1
    })

    :ok
  rescue
    error in [ArgumentError, ErlangError] ->
      # ZERO: typed rescue — kill (System.cmd) failures surface as :error
      # instead of a silent catch-all that hides cleanup problems.
      Logger.error("[McpAutoLoader] Error during duplicate cleanup for '#{server_name}': #{inspect(error)}")
      :error
  end

  # Orders PIDs oldest-first by elapsed running time (`ps -o etimes=`, seconds
  # since start). The head is the genuinely oldest process to preserve; PIDs
  # whose age cannot be read sort last so they are never accidentally kept.
  defp sort_pids_oldest_first(pids) do
    pids
    |> Enum.map(fn pid -> {pid, pid_elapsed_seconds(pid)} end)
    |> Enum.sort_by(fn {_pid, etimes} -> -etimes end)
    |> Enum.map(fn {pid, _etimes} -> pid end)
  end

  defp pid_elapsed_seconds(pid) do
    case System.cmd("ps", ["-o", "etimes=", "-p", Integer.to_string(pid)], stderr_to_stdout: true) do
      {output, 0} ->
        case Integer.parse(String.trim(output)) do
          {seconds, _rest} -> seconds
          :error -> -1
        end

      {_output, _exit_code} ->
        -1
    end
  end

  # Diagnostic and bulk cleanup functions

  # Caller-process cleanup entry point (see cleanup_duplicates/1). Runs the
  # blocking OS work outside the GenServer.
  defp do_cleanup_duplicates(config, nil), do: cleanup_all_duplicates(config)

  defp do_cleanup_duplicates(config, name) when is_binary(name) do
    case find_server_config(config, name) do
      nil ->
        {:error, :server_not_found}

      server_config ->
        case check_for_duplicate_processes(name, server_config) do
          {:duplicates_found, pids} ->
            cleanup_duplicate_processes(name, pids)
            {:ok, %{server: name, duplicates_cleaned: length(pids) - 1}}

          :no_duplicates ->
            {:ok, %{server: name, duplicates_cleaned: 0}}
        end
    end
  end

  defp cleanup_all_duplicates(config) do
    servers = Map.get(config, "mcpServers", %{})

    results =
      servers
      |> Enum.map(fn {name, server_config} ->
        case check_for_duplicate_processes(name, server_config) do
          {:duplicates_found, pids} ->
            cleanup_duplicate_processes(name, pids)
            {name, length(pids) - 1}

          :no_duplicates ->
            {name, 0}
        end
      end)
      |> Enum.filter(fn {_name, count} -> count > 0 end)

    cleaned_servers = Enum.map(results, fn {name, _count} -> name end)
    total_duplicates = Enum.reduce(results, 0, fn {_name, count}, acc -> acc + count end)

    {:ok,
     %{
       cleaned: cleaned_servers,
       summary: %{
         total_duplicates: total_duplicates,
         servers_affected: length(cleaned_servers)
       }
     }}
  end

  defp build_process_diagnostics(config) do
    servers = Map.get(config, "mcpServers", %{})

    servers
    |> Map.new(fn {name, server_config} ->
      running_count = count_running_processes(name, server_config)
      config_sources = detect_config_sources(name)

      {name,
       %{
         running_processes: running_count,
         config_sources: config_sources,
         enabled: Map.get(server_config, "enabled", false),
         auto_load: Map.get(server_config, "autoLoad", false),
         type: Map.get(server_config, "type", "stdio")
       }}
    end)
  end

  defp count_running_processes(_server_name, server_config) do
    case Map.get(server_config, "type", "stdio") do
      "stdio" ->
        command = Map.get(server_config, "command", "")
        args = Map.get(server_config, "args", [])

        pattern =
          case {command, args} do
            {"npx", ["-y", package | _]} -> package
            {cmd, _} when is_binary(cmd) -> Path.basename(cmd)
            _ -> nil
          end

        if pattern do
          case System.cmd("pgrep", ["-c", "-f", pattern], stderr_to_stdout: true) do
            {output, 0} ->
              output |> String.trim() |> String.to_integer()

            {_output, _exit_code} ->
              0
          end
        else
          0
        end

      "http" ->
        # For HTTP servers, we can't easily count processes
        0
    end
  rescue
    _error in [ArgumentError, ErlangError] ->
      # ZERO: typed rescue — pgrep (System.cmd) or to_integer parse failures
      # count as 0 running processes rather than crashing diagnostics.
      0
  end

  defp detect_config_sources(server_name) do
    sources = []

    # Check if defined in project config
    sources = if config_in_project?(server_name), do: ["project" | sources], else: sources

    # Check if defined in external plugin
    sources = if config_in_external_plugin?(server_name), do: ["external_plugin" | sources], else: sources

    # Check Claude Code global config
    sources = if config_in_claude_global?(server_name), do: ["claude_global" | sources], else: sources

    sources
  end

  defp config_in_project?(server_name) do
    config_path = Path.join(File.cwd!(), ".claude/mcp-servers.json")

    case File.read(config_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, config} ->
            get_in(config, ["mcpServers", server_name]) != nil

          {:error, _} ->
            false
        end

      {:error, _} ->
        false
    end
  end

  defp config_in_external_plugin?(server_name) do
    plugin_path =
      Path.join([
        System.user_home!(),
        ".claude/plugins/marketplaces/claude-plugins-official/external_plugins",
        server_name,
        ".mcp.json"
      ])

    case File.read(plugin_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, config} ->
            Map.has_key?(config, server_name) || Map.has_key?(config, "_disabled_#{server_name}")

          {:error, _} ->
            false
        end

      {:error, _} ->
        false
    end
  end

  defp config_in_claude_global?(server_name) do
    home = System.user_home!()

    global_configs = [
      Path.join(home, ".claude/mcp.json"),
      Path.join(home, ".mcp.json")
    ]

    Enum.any?(global_configs, fn config_path ->
      case File.read(config_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, config} ->
              get_in(config, ["mcpServers", server_name]) != nil ||
                get_in(config, ["servers", server_name]) != nil

            {:error, _} ->
              false
          end

        {:error, _} ->
          false
      end
    end)
  end
end
