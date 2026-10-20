defmodule Prismatic.MCP.ServerManager do
  @moduledoc """
  Manages individual MCP server lifecycle and operations.

  Handles starting, stopping, monitoring, and health checking of individual MCP servers
  within the auto-boot infrastructure.
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.PathGuard

  # Server timeout constants
  @startup_timeout 30_000
  @health_check_timeout 5_000
  @shutdown_timeout 15_000
  # Why: when terminating a child stdio server we first send SIGTERM so the
  # process can flush state, then escalate to SIGKILL after this grace window.
  # Long enough to let well-behaved children exit; short enough that BEAM
  # shutdown doesn't stall on a hung child.
  @kill_grace_ms 2_000

  # Why: launchers that can hide a mix/iex/elixir invocation inside their arguments
  # (`sh -c "mix ..."`, `env MIX_ENV=dev mix ...`); see self_spawn?/1.
  @wrapper_launchers ~w(sh bash zsh dash ksh fish env just nohup exec xargs timeout nice time
                        sudo asdf direnv)

  @doc """
  Start the ServerManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  List all configured MCP servers.
  """
  @spec list_servers() :: [map()]
  def list_servers do
    GenServer.call(__MODULE__, :list_servers, 15_000)
  end

  @doc """
  Get the status of a specific server.
  """
  @spec get_server_status(term()) :: {:ok, map()} | {:error, term()}
  def get_server_status(server_name) do
    GenServer.call(__MODULE__, {:get_server_status, server_name}, 15_000)
  end

  @doc """
  Start a specific MCP server.

  Returns `{:skipped, missing_envs}` when the server's `skipIfMissingEnv`
  config lists env vars that are unset/empty, instead of starting npx and
  producing E404/auth-failure noise. See `missing_required_envs/1`.

  Returns `{:error, :already_running}` without spawning anything when the server's
  tracked port is still open. Starting again would overwrite the tracked port and OS
  pid, leaving the previous OS process untracked and therefore unreapable. Use
  `restart_server/1` to replace a running server.

  Returns `{:error, :self_spawn_refused}` for configs matched by `self_spawn?/1`.
  """
  @spec start_server(term()) ::
          {:ok, pid() | port() | atom()} | {:skipped, [String.t()]} | {:error, term()}
  def start_server(server_name) do
    GenServer.call(__MODULE__, {:start_server, server_name}, @startup_timeout + 5_000)
  end

  @doc """
  Stop a specific MCP server.
  """
  @spec stop_server(term()) :: :ok | {:error, term()}
  def stop_server(server_name) do
    GenServer.call(__MODULE__, {:stop_server, server_name}, @shutdown_timeout + 5_000)
  end

  @doc """
  Restart a specific MCP server.
  """
  @spec restart_server(term()) :: {:ok, pid() | port() | atom()} | {:error, term()}
  def restart_server(server_name) do
    GenServer.call(
      __MODULE__,
      {:restart_server, server_name},
      @startup_timeout + @shutdown_timeout + 10_000
    )
  end

  @doc """
  Check the health of a specific server.
  """
  @spec check_server_health(term()) :: {:ok, map()} | {:error, term()}
  def check_server_health(server_name) do
    GenServer.call(__MODULE__, {:check_server_health, server_name}, 15_000)
  end

  # GenServer Callbacks

  @table_name :mcp_servers

  @impl true
  def init(_opts) do
    # Initialize ETS table for server state tracking (idempotent)
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])

      _existing ->
        :ok
    end

    # Load initial server configurations
    load_server_configurations()

    {:ok, %{}}
  end

  @impl true
  def terminate(reason, _state) do
    # Why: BEAM normally cleans up Port-spawned children on supervisor exit, but
    # if the child has detached (some npm/npx packages exec a new process group)
    # the OS-level process can survive. We explicitly SIGTERM each tracked
    # OS pid, wait briefly, then SIGKILL stragglers. This is the corollary
    # to OrphanReaper on the *next* boot — together they guarantee no
    # repo-local mix-mcp-stdio process outlives its parent BEAM.
    Logger.info("[ServerManager] terminate reason=#{inspect(reason)} — reaping children")

    case :ets.whereis(@table_name) do
      :undefined ->
        :ok

      _ ->
        @table_name
        |> :ets.tab2list()
        |> Enum.each(fn {server_name, config} -> reap_server_child(server_name, config) end)

        :ets.delete(@table_name)
    end

    :ok
  rescue
    ArgumentError -> :ok
  end

  defp reap_server_child(server_name, config) do
    case Map.get(config, :os_pid) do
      nil ->
        # No tracked OS pid (HTTP server or Port not yet open) — close port if any
        case Map.get(config, :pid) do
          port when is_port(port) ->
            try do
              Port.close(port)
            rescue
              _ in [ArgumentError, ErlangError] -> :ok
            end

          _ ->
            :ok
        end

      os_pid when is_integer(os_pid) ->
        Logger.info("[ServerManager] terminating #{server_name} os_pid=#{os_pid}")
        _ = System.cmd("kill", ["-TERM", to_string(os_pid)], stderr_to_stdout: true)
        Process.sleep(@kill_grace_ms)

        if alive_pid?(os_pid) do
          _ = System.cmd("kill", ["-KILL", to_string(os_pid)], stderr_to_stdout: true)
        end
    end
  end

  defp alive_pid?(os_pid) do
    case System.cmd("kill", ["-0", to_string(os_pid)], stderr_to_stdout: true) do
      {_, 0} -> true
      {_, _} -> false
    end
  end

  defp port_os_pid(port) when is_port(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, pid} -> pid
      _ -> nil
    end
  end

  defp port_os_pid(_), do: nil

  @impl true
  def handle_call(:list_servers, _from, state) do
    servers =
      :ets.tab2list(@table_name)
      |> Enum.map(fn {name, config} ->
        Map.merge(%{name: name}, config)
      end)

    {:reply, servers, state}
  end

  @impl true
  def handle_call({:get_server_status, server_name}, _from, state) do
    case :ets.lookup(@table_name, server_name) do
      [{^server_name, config}] ->
        {:reply, {:ok, config}, state}

      [] ->
        {:reply, {:error, :server_not_found}, state}
    end
  end

  @impl true
  def handle_call({:start_server, server_name}, _from, state) do
    # Why: a second start used to open a new Port and overwrite the tracked pid/os_pid,
    # so the first OS process became untracked — terminate/2 could never reap it. The
    # entry is left untouched here: the server is running, not failed.
    if tracked_port_alive?(server_name) do
      {:reply, {:error, :already_running}, state}
    else
      case start_server_process(server_name) do
        {:ok, pid} ->
          # Why: Port doesn't expose OS pid directly — extract via Port.info/1
          # so terminate/2 and external diagnostics can target the OS process.
          os_pid = port_os_pid(pid)

          update_server_status(server_name, :running, %{
            pid: pid,
            os_pid: os_pid,
            started_at: DateTime.utc_now()
          })

          {:reply, {:ok, pid}, state}

        {:skipped, missing} ->
          update_server_status(server_name, :skipped, %{missing_envs: missing})
          {:reply, {:skipped, missing}, state}

        {:error, reason} ->
          update_server_status(server_name, :failed, %{error: reason})
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl true
  def handle_call({:stop_server, server_name}, _from, state) do
    case get_server_pid(server_name) do
      {:ok, pid} ->
        case stop_server_process(pid) do
          :ok ->
            update_server_status(server_name, :stopped, %{})
            {:reply, :ok, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:restart_server, server_name}, _from, state) do
    # Stop first
    case get_server_pid(server_name) do
      {:ok, pid} ->
        stop_server_process(pid)

      _ ->
        :ok
    end

    # Then start. Why: this calls start_server_process/1 directly rather than going
    # through the :start_server clause — Port.close/1 above is synchronous, so the old
    # port is already gone and the already-running guard has nothing left to protect.
    case start_server_process(server_name) do
      {:ok, pid} ->
        update_server_status(server_name, :running, %{
          pid: pid,
          os_pid: port_os_pid(pid),
          started_at: DateTime.utc_now()
        })

        {:reply, {:ok, pid}, state}

      {:skipped, missing} ->
        update_server_status(server_name, :skipped, %{missing_envs: missing})
        {:reply, {:skipped, missing}, state}

      {:error, reason} ->
        update_server_status(server_name, :failed, %{error: reason})
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:check_server_health, server_name}, _from, state) do
    case get_server_config(server_name) do
      {:ok, config} ->
        health_result = perform_health_check(server_name, config)
        {:reply, health_result, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info({port, {:exit_status, status}}, state) when is_port(port) do
    # Child MCP server (npx process) exited — typical for npm-404 packages or
    # auth-required servers ("Credentials not found"). Demote to debug so dev
    # logs stay quiet; supervised restart logic owns recovery.
    Logger.debug(fn -> "MCP child port #{inspect(port)} exited with status #{status}" end)
    {:noreply, state}
  end

  @impl true
  def handle_info({port, {:data, _data}}, state) when is_port(port) do
    # Child stdout/stderr stream — npx prints during install + run. Discard
    # silently; child proc is supervised externally (its lifecycle is owned
    # by the npx invocation, not by us reading every chunk).
    {:noreply, state}
  end

  @impl true
  def handle_info({:EXIT, port, _reason}, state) when is_port(port) do
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug(fn -> "MCP.ServerManager unhandled message: #{inspect(msg)}" end)
    {:noreply, state}
  end

  # Private Functions

  defp load_server_configurations do
    # Load from .claude/mcp-servers.json under the umbrella root. Why not PWD: the
    # AutoBootOrchestrator reads the same file from PathGuard.project_root/0, and the shell's
    # PWD can differ from the BEAM's root, so the two loaded different configurations (#2089).
    config_path = Path.join([PathGuard.project_root(), ".claude", "mcp-servers.json"])

    case File.read(config_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"mcpServers" => servers}} ->
            Enum.each(servers, fn {name, config} ->
              server_config = %{
                name: name,
                type: get_server_type(config),
                config: config,
                status: :stopped,
                pid: nil,
                uptime_seconds: 0,
                health_status: :unknown,
                last_health_check: nil,
                restart_count: 0
              }

              :ets.insert(@table_name, {name, server_config})
            end)

            Logger.info("Loaded #{map_size(servers)} MCP server configurations")

          {:error, reason} ->
            Logger.error("Failed to parse MCP servers config: #{inspect(reason)}")
            create_default_config()
        end

      {:error, reason} ->
        Logger.warning("Failed to read MCP servers config: #{inspect(reason)}")
        create_default_config()
    end
  end

  defp create_default_config do
    # Create basic default configuration
    default_servers = %{
      "prismatic-mcp" => %{
        "command" => "npx",
        "args" => ["prismatic-mcp"],
        "env" => %{}
      }
    }

    Enum.each(default_servers, fn {name, config} ->
      server_config = %{
        name: name,
        type: get_server_type(config),
        config: config,
        status: :stopped,
        pid: nil,
        uptime_seconds: 0,
        health_status: :unknown,
        last_health_check: nil,
        restart_count: 0
      }

      :ets.insert(@table_name, {name, server_config})
    end)

    Logger.info("Created default MCP server configuration")
  end

  defp get_server_type(config) do
    cond do
      Map.has_key?(config, "command") -> :stdio
      Map.has_key?(config, "baseUrl") -> :http
      true -> :stdio
    end
  end

  defp start_server_process(server_name) do
    case get_server_config(server_name) do
      {:ok, config} ->
        case config.type do
          :stdio -> start_stdio_server(server_name, config.config)
          :http -> start_http_server(server_name, config.config)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp start_stdio_server(server_name, config) do
    case {self_spawn?(config), missing_required_envs(config)} do
      {true, _missing} ->
        Logger.warning(
          "Refusing to start stdio MCP server #{server_name}: its command launches " <>
            "mix/iex/elixir, which boots this umbrella with its own server manager and " <>
            "would spawn recursively"
        )

        {:error, :self_spawn_refused}

      {false, []} ->
        do_start_stdio_server(server_name, config)

      {false, missing} ->
        Logger.info(fn ->
          "Skipping stdio MCP server #{server_name}: missing env #{Enum.join(missing, ", ")} (skipIfMissingEnv)"
        end)

        {:skipped, missing}
    end
  end

  defp do_start_stdio_server(server_name, config) do
    command = Map.get(config, "command")
    args = Map.get(config, "args", [])
    env = Map.get(config, "env", %{})

    case System.find_executable(command) do
      nil ->
        Logger.error("Executable not found for stdio server #{server_name}: #{command}")
        {:error, {:executable_not_found, command}}

      executable ->
        try do
          port =
            Port.open(
              {:spawn_executable, executable},
              [
                :binary,
                :exit_status,
                args: Enum.map(args, &to_charlist(expand_env_placeholders(&1))),
                env:
                  Enum.map(env, fn {k, v} ->
                    {to_charlist(expand_env_placeholders(k)),
                     to_charlist(expand_env_placeholders(v))}
                  end),
                cd: to_charlist(PathGuard.project_root())
              ]
            )

          Logger.info("Started stdio MCP server: #{server_name}")
          {:ok, port}
        rescue
          e in [ArgumentError, ErlangError, RuntimeError] ->
            Logger.error("Failed to start stdio server #{server_name}: #{inspect(e)}")
            {:error, {:startup_failed, e}}
        end
    end
  end

  @doc """
  Expand `${VAR}` placeholders by reading `System.get_env/1` at runtime.

  `mcp-servers.json` carries values like `"${CONTEXT7_API_KEY}"` that must
  resolve to the actual env value before being passed to `Port.open/2`.
  Missing env vars expand to empty string. Non-binary inputs are returned
  unchanged. Public to enable regression tests for charlist-conversion bug.
  """
  @spec expand_env_placeholders(any()) :: any()
  def expand_env_placeholders(value) when is_binary(value) do
    Regex.replace(~r/\$\{([A-Z_][A-Z0-9_]*)\}/, value, fn _, var ->
      System.get_env(var) || ""
    end)
  end

  def expand_env_placeholders(value), do: value

  @doc """
  Return env var names listed in `config["skipIfMissingEnv"]` that are
  currently unset or empty in `System.get_env/1`.

  Honored by `start_stdio_server/2` so that servers configured with optional
  credentials are SKIPPED cleanly when env is absent, instead of emitting
  npm E404 / auth-failure noise. Public to enable regression tests.
  """
  @spec missing_required_envs(map()) :: [String.t()]
  def missing_required_envs(config) when is_map(config) do
    config
    |> Map.get("skipIfMissingEnv", [])
    |> Enum.filter(fn var ->
      case System.get_env(var) do
        nil -> true
        "" -> true
        _ -> false
      end
    end)
  end

  def missing_required_envs(_), do: []

  @doc """
  Returns true when a server config would launch `mix` — directly, through
  `elixir`/`iex -S mix`, or hidden inside a shell or launcher wrapper.

  ## Why every mix launch is refused

  On 2026-10-06 the entry `prismatic-mcp-stdio` (`mix mcp.stdio`) was started by the
  AutoBootOrchestrator of a node that was itself `mix mcp.stdio`. The child booted the
  full umbrella, including another ServerManager and AutoBootOrchestrator, which did
  the same: 26 nested BEAMs and 65 GB of swap.

  The first guard was a denylist of two task names (`mcp.stdio`, `mcp.serve`). It missed
  `mix mcp.daemon`, `mix mcp.autoboot`, `mix phx.server` and `mix run`, all of which
  boot the same supervision tree. No legitimate external MCP server in
  `.claude/mcp-servers.json` is a mix task, and any mix task run from this directory
  boots or at least compiles this umbrella, so the rule is now: no mix launch at all.

  ## Recognised forms

    * command basename `mix`, whatever the arguments (`mix phx.server`, `/usr/bin/mix run`)
    * command basename `elixir` or `iex` with a `mix` argument (`elixir -S mix ...`)
    * a wrapper launcher (a shell, `env`, `just`, `nohup`, `exec`, `xargs`, `timeout`, `nice`,
      `time`, `sudo`, `asdf`, `direnv`) whose joined arguments contain `mix`, `iex` or
      `elixir` as a command word — `sh -c "cd x && mix mcp.stdio"`,
      `bash -lc "mix run"`, `env MIX_ENV=dev mix mcp.stdio`, `sh -c "/usr/bin/mix run"`

  The wrapper match is word-bounded, so an argument such as `mixer` is not flagged.
  The cost is a possible false positive: a foreign server launched through a wrapper with
  `mix`, `iex` or `elixir` as an ordinary argument is refused too. Refusing is the safe
  side, and no entry in the registry has that shape.

  ## Known limit

  Indirection that does not spell out the launcher cannot be seen from the config:
  `just serve` or a script file that runs mix internally returns false. The child-side
  guard in `Mix.Tasks.Mcp.Stdio` covers the MCP task for those cases.

  `start_server/1` refuses a matching config unconditionally with
  `{:error, :self_spawn_refused}`, whatever `.claude/mcp-servers.json` says.
  """
  @spec self_spawn?(term()) :: boolean()
  def self_spawn?(%{"command" => command} = config) when is_binary(command) do
    args = config |> Map.get("args", []) |> binary_args()

    case Path.basename(command) do
      "mix" ->
        true

      launcher when launcher in ~w(elixir iex) ->
        Enum.any?(args, &(Path.basename(&1) == "mix"))

      launcher when launcher in @wrapper_launchers ->
        wrapped_beam_launcher?(Enum.join(args, " "))

      _other ->
        false
    end
  end

  def self_spawn?(_config), do: false

  # Why: a malformed config (args not a list, non-string elements) must not crash the
  # manager; it simply contributes nothing to the match.
  defp binary_args(args) when is_list(args), do: Enum.filter(args, &is_binary/1)
  defp binary_args(_args), do: []

  # Why: the launcher must appear as a command word — at the start, or after whitespace,
  # a shell separator (`;`, `&`, `|`, `(`) or a path separator (`/usr/bin/mix`) — and be
  # followed by whitespace, a shell terminator, a quote or the end, so `mixer` and
  # `remix-server` do not match while `mix; true`, `(mix)` and `'mix' run` do.
  defp wrapped_beam_launcher?(joined_args) do
    Regex.match?(~r{(^|[\s;&|(/'"`])(mix|iex|elixir)(\s|$|[;&|)'"`])}, joined_args)
  end

  defp start_http_server(_server_name, _config) do
    # HTTP servers are typically external services that we connect to
    # but don't start ourselves. We just verify connectivity.
    {:ok, :external}
  end

  defp stop_server_process(pid) when is_port(pid) do
    Port.close(pid)
    :ok
  rescue
    e ->
      Logger.error("Failed to stop server process: #{inspect(e)}")
      {:error, e}
  end

  defp stop_server_process(:external) do
    # External HTTP servers are not managed by us
    :ok
  end

  defp stop_server_process(pid) do
    Logger.warning("Unknown PID type for stopping: #{inspect(pid)}")
    :ok
  end

  defp get_server_pid(server_name) do
    case :ets.lookup(@table_name, server_name) do
      [{^server_name, config}] ->
        case Map.get(config, :pid) do
          nil -> {:error, :not_running}
          pid -> {:ok, pid}
        end

      [] ->
        {:error, :server_not_found}
    end
  end

  # True only for a tracked stdio port that is still open. :external (HTTP), nil and a
  # closed port all mean there is no OS process a new start could orphan.
  defp tracked_port_alive?(server_name) do
    case :ets.lookup(@table_name, server_name) do
      [{^server_name, entry}] ->
        case Map.get(entry, :pid) do
          port when is_port(port) -> Port.info(port) != nil
          _other -> false
        end

      [] ->
        false
    end
  end

  defp get_server_config(server_name) do
    case :ets.lookup(@table_name, server_name) do
      [{^server_name, config}] -> {:ok, config}
      [] -> {:error, :server_not_found}
    end
  end

  defp update_server_status(server_name, status, updates) do
    case :ets.lookup(@table_name, server_name) do
      [{^server_name, config}] ->
        updated_config =
          config
          |> Map.put(:status, status)
          |> Map.merge(updates)
          |> Map.put(:last_updated, DateTime.utc_now())

        :ets.insert(@table_name, {server_name, updated_config})

      [] ->
        Logger.error("Attempted to update status for unknown server: #{server_name}")
    end
  end

  defp perform_health_check(server_name, config) do
    case config.type do
      :stdio -> check_stdio_health(config)
      :http -> check_http_health(config)
    end
  rescue
    e ->
      Logger.error("Health check failed for #{server_name}: #{inspect(e)}")
      {:error, {:health_check_failed, e}}
  end

  defp check_stdio_health(config) do
    case Map.get(config, :pid) do
      nil ->
        {:error, :not_running}

      pid when is_port(pid) ->
        # Check if port is still alive
        port_info = Port.info(pid)

        if port_info do
          {:ok, %{status: :running, type: :stdio}}
        else
          {:error, :process_dead}
        end

      _other ->
        {:ok, %{status: :running, type: :stdio}}
    end
  end

  defp check_http_health(config) do
    base_url = Map.get(config.config, "baseUrl", "http://localhost:4000")
    health_url = base_url <> "/health"

    case Req.get(health_url, receive_timeout: @health_check_timeout, retry: false) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, health_data} -> {:ok, health_data}
          {:error, _} -> {:ok, %{status: "ok", raw: body}}
        end

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  rescue
    _error ->
      # HTTP client might not be available, fall back to basic check
      fallback_url = Map.get(config.config, "baseUrl", "http://localhost:4000")

      case :inet.gethostbyname(extract_host_from_url(fallback_url)) do
        {:ok, _} ->
          {:ok, %{status: :reachable, type: :http, check: :dns_fallback}}

        {:error, reason} ->
          {:error, {:dns_error, reason}}
      end
  end

  defp extract_host_from_url(url) do
    uri = URI.parse(url)
    String.to_charlist(uri.host || "localhost")
  end
end
