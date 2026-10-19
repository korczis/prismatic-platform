defmodule Prismatic.MCP.AutoBootOrchestrator do
  @moduledoc """
  Auto-Boot Orchestrator for MCP Infrastructure.

  Coordinates automatic startup of 25+ MCP servers in the correct dependency order
  and provides unified health monitoring across the entire ecosystem.

  ## Architecture

  The orchestrator operates in 4 phases:

  1. **Foundation Phase** - Start existing Daemon infrastructure
  2. **Priority Servers** - Start essential internal HTTP servers (P1-P5)
  3. **External Servers** - Start stdio servers with dependencies (P6-P20)
  4. **Validation Phase** - Health check all servers and mark ready

  ## Server Tiers

  - **Essential** (P1-P5): Must start successfully or block session
  - **Important** (P6-P15): Warn on failure but continue
  - **Optional** (P16-P20): Log failures only

  ## Usage

      # Start auto-boot orchestrator
      {:ok, pid} = AutoBootOrchestrator.start_link([])

      # Trigger full startup
      :ok = AutoBootOrchestrator.start_all_servers()

      # Check status
      %{phase: :ready, servers: %{...}} = AutoBootOrchestrator.get_status()

      # Attempt recovery
      :ok = AutoBootOrchestrator.recover_failed_servers()

  ## Opt-in (#2089)

  The orchestrator is dormant unless auto-boot is enabled: `init/1` with `autoboot: true`,
  or `config :prismatic_mcp, autoboot: true` (`config/runtime.exs` derives it from
  `PRISMATIC_MCP_AUTOBOOT` at boot, and `config/test.exs` pins it off). The application env
  also boots the fleet when the orchestrator initialises; the `init/1` option only enables
  it, and `boot_on_init: true` adds the boot. `mix mcp.autoboot start` enables it for its
  run. A dormant orchestrator starts, health-checks and recovers nothing,
  `start_all_servers/0` replies `{:error, :not_enabled}`, and `stop_all_servers/0` leaves it
  dormant.

  When enabled, the orchestrator still manages only what it was asked to manage:

    * the health-check timer is armed when a boot begins, not by `init/1`, and cancelled by
      `stop_all_servers/0`; a second start never arms a second timer;
    * `stop_all_servers/0` also cancels the pending boot step, and a boot step that arrives
      while no boot is in progress is ignored, so no phase starts servers after a stop;
    * `:started` holds the names a boot phase asked `ServerManager` to start (including an
      `already_running` reply and a start that failed, which keeps the retry-by-health-check
      path for servers that came up before Phoenix did). Only those names are ever
      recovered. A server outside `:started` that probes unhealthy is `:not_started`, never
      `:failed`. `stop_all_servers/0` clears the set.

  The configuration is read from `PathGuard.project_root/0` (the umbrella root), the same
  root `ServerManager` reads it from and spawns stdio servers in.

  ## Integration

  Leverages existing infrastructure:
  - `Prismatic.MCP.Daemon` - Production daemon with health monitoring
  - `Prismatic.MCP.ServerManager` - Individual server lifecycle
  - `Prismatic.MCP.HealthAggregator` - Unified health view
  - `.claude/mcp-servers.json` - Server definitions and priorities
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.{Daemon, HealthAggregator, PathGuard, ServerManager}

  @mcp_servers_config_path ".claude/mcp-servers.json"
  # 2 minutes max startup
  @startup_timeout 120_000
  # 30 seconds between health checks
  @health_check_interval 30_000
  # Max consecutive recovery attempts before marking server :exhausted.
  # Stops the every-30s "Essential servers failed, attempting auto-recovery"
  # log spam when a server is permanently broken (e.g., npm package missing,
  # required env var unset, or chicken-and-egg with phx.server not yet up).
  # Exhausted servers can be re-enabled by restarting the orchestrator.
  @max_recovery_attempts 5

  # Why: statuses that end automatic management of a server. `:exhausted` used up its
  # recovery budget; `:skipped` is missing an env var listed in `skipIfMissingEnv`, which
  # no retry can supply. Health checks and boot phases must leave both untouched: every
  # code path that rewrote them to :failed re-armed recovery and made the cap ineffective.
  @terminal_statuses [:exhausted, :skipped]

  # Phoenix readiness wait — eliminates chicken-and-egg econnrefused warnings
  # for the 5 prismatic-* HTTP MCP servers. Foundation phase completes fast,
  # but Phase 2 (priority HTTP servers) tries to reach localhost:4000/api/mcp/*
  # BEFORE phx.server has finished booting. We poll port 4000 with a TCP
  # connect (fast, no Req startup overhead) every @phoenix_wait_interval ms,
  # up to @phoenix_wait_max_attempts. After max attempts, we proceed anyway
  # and let the per-server retry/exhaust logic handle persistent failures.
  @phoenix_wait_interval 1_000
  @phoenix_wait_max_attempts 60
  @phoenix_probe_port 4000
  @phoenix_probe_timeout 500

  # The self-sent messages of one boot chain, in order.
  @boot_steps [
    :execute_foundation_phase,
    :wait_for_phoenix,
    :execute_priority_servers_phase,
    :execute_external_servers_phase,
    :execute_validation_phase
  ]

  @type phase ::
          :dormant
          | :idle
          | :foundation
          | :priority_servers
          | :external_servers
          | :validation
          | :ready
          | :error
  @type server_status ::
          :starting | :running | :failed | :unknown | :not_started | :exhausted | :skipped
  @type server_tier :: :essential | :important | :optional

  defmodule State do
    @moduledoc false
    defstruct [
      :phase,
      :servers,
      :health_check_ref,
      :startup_ref,
      :config,
      :started_at,
      :errors,
      phoenix_wait_attempts: 0,
      started: MapSet.new(),
      health_check_interval: 30_000
    ]

    @type t :: %__MODULE__{
            phase: Prismatic.MCP.AutoBootOrchestrator.phase(),
            servers: map(),
            health_check_ref: reference() | nil,
            startup_ref: reference() | nil,
            config: map(),
            started_at: DateTime.t() | nil,
            errors: list(),
            phoenix_wait_attempts: non_neg_integer(),
            started: MapSet.t(String.t()),
            health_check_interval: pos_integer()
          }
  end

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Starts the Auto-Boot Orchestrator GenServer.

  ## Options

    * `:config_path` - Path to MCP servers config (default: .claude/mcp-servers.json)
    * `:startup_timeout` - Maximum startup time in ms (default: 120000)
    * `:health_check_interval` - Health check interval in ms (default: 30000)
    * `:autoboot` - `true` enables the orchestrator regardless of the `:prismatic_mcp,
      :autoboot` application env (default: that env, which defaults to `false`)
    * `:boot_on_init` - `true` begins a boot as soon as the orchestrator is initialised
      (default: the `:prismatic_mcp, :autoboot` application env)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts all MCP servers in the correct dependency order.

  Returns `:ok` immediately and performs startup asynchronously.
  Use `get_status/0` to monitor progress.

  A dormant orchestrator refuses with `{:error, reason}`, `reason` being the cause from
  `dormant_reason/0` (`:not_enabled`, `:mcp_disabled` or `:stdio_mode`); a boot in progress
  refuses with `{:error, {:already_starting, phase}}`. `refusal_message/1` turns either
  into a sentence for an operator.
  """
  @spec start_all_servers() :: :ok | {:error, term()}
  def start_all_servers do
    GenServer.call(__MODULE__, :start_all_servers, 5_000)
  end

  @doc """
  Explains a `start_all_servers/0` or `recover_failed_servers/0` refusal to an operator.

  Why: on a default node the orchestrator is dormant (#2089), so a "start" or "recover"
  action in the web UI, the API or `mix mcp.autoboot` is refused with `:not_enabled`.
  Rendered as an inspected atom, that read as a failure with no remedy; the remedy is to opt
  in.
  """
  @spec refusal_message(term()) :: String.t()
  def refusal_message(:not_enabled) do
    "MCP auto-boot is opt-in and not enabled on this node: restart it with " <>
      "PRISMATIC_MCP_AUTOBOOT=1 (or config :prismatic_mcp, autoboot: true) to manage servers"
  end

  def refusal_message(:mcp_disabled),
    do: "MCP is disabled on this node (PRISMATIC_MCP_DISABLED); unset it and restart the node"

  def refusal_message(:stdio_mode),
    do: "this node is a mix mcp.stdio server, whose MCP client starts its own servers"

  def refusal_message({:already_starting, phase}),
    do: "MCP server startup is already in progress (phase #{phase})"

  def refusal_message(reason), do: "MCP orchestrator refused: #{inspect(reason)}"

  @doc """
  Returns comprehensive status of the orchestrator and all servers.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 10_000)
  end

  @doc """
  Returns health status across the entire MCP ecosystem.
  """
  @spec get_health() :: {:ok, map()} | {:error, term()}
  def get_health do
    GenServer.call(__MODULE__, :get_health, 10_000)
  end

  @doc """
  Attempts to recover failed servers.

  Uses escalating recovery strategies:
  1. Individual server restart
  2. Process group restart
  3. Full daemon restart

  Only servers this orchestrator started are recovered. A dormant orchestrator started none
  and refuses with `{:error, reason}` (see `refusal_message/1`).
  """
  @spec recover_failed_servers() :: :ok | {:error, term()}
  def recover_failed_servers do
    GenServer.call(__MODULE__, :recover_failed_servers, 30_000)
  end

  @doc """
  Stops all servers gracefully.
  """
  @spec stop_all_servers() :: :ok
  def stop_all_servers do
    GenServer.call(__MODULE__, :stop_all_servers, 30_000)
  end

  @doc """
  Returns list of essential server names that must be running.
  """
  @spec essential_servers() :: list(String.t())
  def essential_servers do
    GenServer.call(__MODULE__, :essential_servers, 5_000)
  end

  @doc """
  Returns true if the orchestrator is ready and all essential servers are healthy.
  Returns false if MCP is disabled (dormant state).
  """
  @spec ready?() :: boolean()
  def ready? do
    case get_status() do
      %{phase: :dormant} -> false
      %{phase: :ready, essential_healthy: true} -> true
      _ -> false
    end
  end

  @doc """
  Returns why the orchestrator must stay dormant, or `nil` when it may manage servers.

  Dormant means no server is ever started, health-checked or recovered. Three causes, in
  order of precedence:

    * `{:mcp_disabled, _}` - `PRISMATIC_MCP_DISABLED` is `"true"` or `"1"`.
    * `{:stdio_mode, _}` - this BEAM is a `mix mcp.stdio` server (`MCP_STDIO_MODE=1`).
    * `{:not_enabled, _}` - auto-boot is opt-in (#2089) and neither `opts[:autoboot]` nor
      the `:prismatic_mcp, :autoboot` application env is `true`.

  `dormant_reason/0` reads only the environment and the application env, so it answers for
  the supervised singleton, which is started without options.

  Why stdio mode is dormant: a stdio server belongs to one MCP client session, and that
  client launches its own servers from `.mcp.json`. When the orchestrator ran here, its
  30-second health check marked never-started essential servers `:failed` and "recovered"
  them, which included `prismatic-mcp-stdio` itself (`mix mcp.stdio`). Each child repeated
  this, so the process tree grew without bound (2026-10-06: 26 nested BEAMs, 65 GB swap).
  """
  @spec dormant_reason() :: {:mcp_disabled | :stdio_mode | :not_enabled, String.t()} | nil
  def dormant_reason, do: dormant_reason([])

  @doc """
  Same as `dormant_reason/0`, with `opts[:autoboot]` (as passed to `start_link/1`) able to
  enable an orchestrator whose application env leaves auto-boot off.
  """
  @spec dormant_reason(keyword()) ::
          {:mcp_disabled | :stdio_mode | :not_enabled, String.t()} | nil
  def dormant_reason(opts) when is_list(opts) do
    cond do
      System.get_env("PRISMATIC_MCP_DISABLED") in ["true", "1"] ->
        {:mcp_disabled, "MCP disabled via PRISMATIC_MCP_DISABLED"}

      System.get_env("MCP_STDIO_MODE") == "1" ->
        {:stdio_mode, "running inside a mix mcp.stdio server (MCP_STDIO_MODE=1)"}

      not autoboot_enabled?(opts) ->
        {:not_enabled,
         "MCP auto-boot is opt-in; set PRISMATIC_MCP_AUTOBOOT=1, " <>
           "config :prismatic_mcp, autoboot: true, or run mix mcp.autoboot start"}

      true ->
        nil
    end
  end

  defp autoboot_enabled?(opts) do
    Keyword.get(opts, :autoboot) == true or
      Application.get_env(:prismatic_mcp, :autoboot, false) == true
  end

  @doc """
  Returns true when a server entry from `.claude/mcp-servers.json` may be started
  automatically, by boot phases or by health-check recovery.

  Both `"enabled": false` and `"autoLoad": false` opt an entry out. A missing key means
  `true`, matching the config's existing convention.
  """
  @spec autoloadable?(term()) :: boolean()
  def autoloadable?(server_config) when is_map(server_config) do
    Map.get(server_config, "enabled", true) != false and
      Map.get(server_config, "autoLoad", true) != false
  end

  def autoloadable?(_server_config), do: false

  @doc """
  Classifies a health-probe result as `:healthy`, `:unhealthy` or `:inconclusive`.

  A probe that timed out or whose callee exited says nothing about the server itself.
  Counting it as unhealthy would spend the recovery budget on a busy `HealthAggregator`
  and permanently retire a healthy server after a few slow ticks, so the health check
  leaves the entry unchanged for `:inconclusive`.
  """
  @spec probe_outcome(term()) :: :healthy | :unhealthy | :inconclusive
  def probe_outcome({:ok, _health}), do: :healthy

  def probe_outcome({:error, reason})
      when reason in [:health_check_timeout, :server_manager_timeout],
      do: :inconclusive

  def probe_outcome({:error, {:exit, _reason}}), do: :inconclusive
  def probe_outcome(_other), do: :unhealthy

  @doc """
  Maps a `Prismatic.MCP.ServerManager.start_server/1` reply to `:ok | {:error, reason}`.

  `start_server/1` replies `{:ok, port_or_pid}` on success. This function used to match only
  `:ok`, so every successful spawn raised `CaseClauseError`, was rescued as a failure, and
  was retried every health check, spawning another live child each time.
  """
  @spec normalize_start_result(term()) :: :ok | {:error, term()}
  def normalize_start_result({:ok, _handle}), do: :ok
  def normalize_start_result({:error, :already_running}), do: :ok
  def normalize_start_result({:skipped, missing_envs}), do: {:error, {:skipped, missing_envs}}
  def normalize_start_result({:error, reason}), do: {:error, reason}
  def normalize_start_result(other), do: {:error, {:unexpected_start_result, other}}

  # =============================================================================
  # Server Callbacks
  # =============================================================================

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    case dormant_reason(opts) do
      {reason, message} = dormant ->
        Logger.info("[MCP.AutoBootOrchestrator] #{message} (#{reason}), entering dormant state")

        # Return a minimal dormant state with no servers and no health checks
        state = %State{
          phase: :dormant,
          servers: %{},
          health_check_ref: nil,
          startup_ref: nil,
          config: %{"mcpServers" => %{}},
          started_at: nil,
          errors: [dormant]
        }

        {:ok, state}

      nil ->
        init_active(opts)
    end
  catch
    {:config_error, reason} ->
      {:stop, {:config_error, reason}}
  end

  defp init_active(opts) do
    config_path = Keyword.get(opts, :config_path, @mcp_servers_config_path)
    _startup_timeout = Keyword.get(opts, :startup_timeout, @startup_timeout)
    health_check_interval = Keyword.get(opts, :health_check_interval, @health_check_interval)

    result = load_server_config(config_path)
    is_test_env = System.get_env("MIX_ENV") == "test"
    is_dev_env = System.get_env("MIX_ENV") == "dev"

    # In test/dev environment, gracefully degrade if config is missing
    {config, init_warning} =
      case {result, is_test_env, is_dev_env} do
        {{:ok, config}, _, _} ->
          {config, nil}

        {{:error, reason}, true, _} ->
          Logger.warning(
            "[MCP.AutoBootOrchestrator] Config not found in test env, using empty config: #{inspect(reason)}"
          )

          {%{"mcpServers" => %{}}, {:degraded, reason}}

        {{:error, reason}, false, true} ->
          Logger.warning(
            "[MCP.AutoBootOrchestrator] Config not found in dev env, using empty config: #{inspect(reason)}"
          )

          {%{"mcpServers" => %{}}, {:degraded, reason}}

        {{:error, reason}, false, false} ->
          Logger.warning(
            "[MCP.AutoBootOrchestrator] Config not found in prod env, using empty config: #{inspect(reason)}"
          )

          {%{"mcpServers" => %{}}, {:degraded, reason}}
      end

    state = %State{
      phase: :idle,
      servers: initialize_server_states(config),
      health_check_ref: nil,
      startup_ref: nil,
      config: config,
      started_at: nil,
      errors: if(init_warning, do: [init_warning], else: []),
      health_check_interval: health_check_interval
    }

    Logger.info("[MCP.AutoBootOrchestrator] Initialized with #{map_size(state.servers)} servers")

    # Why no health-check timer here: armed in init/1, it ran in every non-dormant node
    # whether or not any phase ever started a server, and turned never-started entries into
    # :failed ones that recovery then spawned (#2089). start_all_servers/0 arms it.
    #
    # Why boot_on_init: `config :prismatic_mcp, autoboot: true` (PRISMATIC_MCP_AUTOBOOT=1)
    # promises a booted fleet, and nothing else in the umbrella calls start_all_servers/0
    # at boot. `opts[:autoboot]` alone only enables the orchestrator (tests drive it).
    if boot_on_init?(opts), do: send(self(), :autoboot_start)

    {:ok, state}
  end

  defp boot_on_init?(opts) do
    Keyword.get(opts, :boot_on_init, Application.get_env(:prismatic_mcp, :autoboot, false)) ==
      true
  end

  @impl true
  def handle_call(:start_all_servers, _from, %State{phase: :dormant} = state) do
    [{reason, message} | _] = state.errors
    Logger.warning("[MCP.AutoBootOrchestrator] Cannot start servers - #{message}")

    {:reply, {:error, reason}, state}
  end

  def handle_call(:start_all_servers, _from, %State{phase: :idle} = state) do
    {:reply, :ok, begin_boot(state)}
  end

  def handle_call(:start_all_servers, _from, %State{phase: phase} = state) do
    {:reply, {:error, {:already_starting, phase}}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = build_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    health = aggregate_health(state)
    {:reply, {:ok, health}, state}
  end

  @impl true
  # Why a refusal: a dormant orchestrator started nothing, so recovery has nothing to act on,
  # and replying :ok made `mix mcp.autoboot recover` (a fresh, dormant BEAM) report success
  # for a recovery that could not run.
  def handle_call(:recover_failed_servers, _from, %State{phase: :dormant} = state) do
    [{reason, _message} | _] = state.errors
    {:reply, {:error, reason}, state}
  end

  def handle_call(:recover_failed_servers, _from, state) do
    {:ok, updated_state} = attempt_recovery(state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:stop_all_servers, _from, %State{phase: :dormant} = state) do
    # Why a separate clause: rewriting :dormant to :idle would unlock start_all_servers/0
    # on a node that must start nothing. A dormant orchestrator started nothing to stop.
    {:reply, :ok, state}
  end

  def handle_call(:stop_all_servers, _from, state) do
    Logger.info("[MCP.AutoBootOrchestrator] Stopping all servers...")

    # Stop all servers gracefully
    stop_result = stop_servers_gracefully(state)

    # Why cancel and clear: a stopped orchestrator manages nothing. A live timer would keep
    # ticking (and a later start would add a second chain), and names left in :started
    # would make recovery restart servers the user just stopped.
    updated_state = %{
      state
      | phase: :idle,
        servers: reset_server_states(state.servers),
        started_at: nil,
        started: MapSet.new(),
        health_check_ref: cancel_health_check(state.health_check_ref),
        # Why: a boot phase still pending would start the servers this stop just stopped.
        startup_ref: cancel_boot_chain(state.startup_ref),
        phoenix_wait_attempts: 0
    }

    {:reply, stop_result, updated_state}
  end

  @impl true
  def handle_call(:essential_servers, _from, state) do
    essential = get_essential_server_names(state.config)
    {:reply, essential, state}
  end

  @impl true
  def handle_info(:autoboot_start, %State{phase: :idle} = state) do
    {:noreply, begin_boot(state)}
  end

  def handle_info(:autoboot_start, state), do: {:noreply, state}

  # Why: stop_all_servers/0 cancels the chain and flushes a fired step, so a step that still
  # arrives in a phase without a boot in progress is stale and must start nothing.
  def handle_info(step, %State{phase: phase} = state)
      when step in @boot_steps and phase in [:idle, :dormant] do
    Logger.debug(fn -> "[MCP.AutoBootOrchestrator] Ignoring stale #{step} in #{phase}" end)
    {:noreply, state}
  end

  def handle_info(:execute_foundation_phase, state) do
    case execute_foundation_phase(state) do
      {:ok, updated_state} ->
        # Wait for phx.server to be ready before Phase 2 (priority HTTP servers
        # need localhost:4000). Eliminates 5x prismatic-* econnrefused warnings
        # at boot. See @phoenix_wait_* module attributes for tuning.
        startup_ref = Process.send_after(self(), :wait_for_phoenix, 2_000)
        {:noreply, %{updated_state | startup_ref: startup_ref}}

      {:error, reason} ->
        Logger.error("[MCP.AutoBootOrchestrator] Foundation phase failed: #{inspect(reason)}")
        error_state = %{state | phase: :error, errors: [reason | state.errors]}
        {:noreply, error_state}
    end
  end

  def handle_info(:wait_for_phoenix, state) do
    case probe_phoenix_ready(state.phoenix_wait_attempts) do
      :ready ->
        elapsed = state.phoenix_wait_attempts * @phoenix_wait_interval

        if state.phoenix_wait_attempts > 0 do
          Logger.info(
            "[MCP.AutoBootOrchestrator] Phoenix ready after #{elapsed}ms wait — " <>
              "proceeding to Priority Servers phase"
          )
        end

        startup_ref = Process.send_after(self(), :execute_priority_servers_phase, 100)
        {:noreply, %{state | startup_ref: startup_ref}}

      :waiting ->
        startup_ref = Process.send_after(self(), :wait_for_phoenix, @phoenix_wait_interval)

        {:noreply,
         %{
           state
           | startup_ref: startup_ref,
             phoenix_wait_attempts: state.phoenix_wait_attempts + 1
         }}

      :timeout ->
        Logger.warning(
          "[MCP.AutoBootOrchestrator] Phoenix not ready after " <>
            "#{@phoenix_wait_max_attempts * @phoenix_wait_interval}ms — proceeding anyway. " <>
            "prismatic-* HTTP servers will fail initial load + retry via health checks. " <>
            "After #{@max_recovery_attempts} recovery attempts without a healthy check, " <>
            "each transitions to :exhausted."
        )

        startup_ref = Process.send_after(self(), :execute_priority_servers_phase, 100)
        {:noreply, %{state | startup_ref: startup_ref}}
    end
  end

  @impl true
  def handle_info(:execute_priority_servers_phase, state) do
    case execute_priority_servers_phase(state) do
      {:ok, updated_state} ->
        # Schedule next phase
        startup_ref = Process.send_after(self(), :execute_external_servers_phase, 3_000)
        {:noreply, %{updated_state | startup_ref: startup_ref}}

      {:error, reason, attempted_state} ->
        Logger.error(
          "[MCP.AutoBootOrchestrator] Priority servers phase failed: #{inspect(reason)}"
        )

        # attempted_state keeps the :started names of the servers that came up before the
        # failing one, so they stay under health-check management.
        error_state = %{attempted_state | phase: :error, errors: [reason | state.errors]}
        {:noreply, error_state}
    end
  end

  @impl true
  def handle_info(:execute_external_servers_phase, state) do
    {:ok, updated_state} = execute_external_servers_phase(state)
    # Schedule validation phase
    startup_ref = Process.send_after(self(), :execute_validation_phase, 5_000)
    {:noreply, %{updated_state | startup_ref: startup_ref}}
  end

  @impl true
  def handle_info(:execute_validation_phase, state) do
    case execute_validation_phase(state) do
      {:ok, updated_state} ->
        Logger.info("[MCP.AutoBootOrchestrator] All phases complete - MCP infrastructure ready")
        {:noreply, %{updated_state | phase: :ready, startup_ref: nil}}

      {:error, reason} ->
        Logger.error("[MCP.AutoBootOrchestrator] Validation phase failed: #{inspect(reason)}")
        error_state = %{state | phase: :error, errors: [reason | state.errors]}
        {:noreply, error_state}
    end
  end

  @impl true
  def handle_info(:health_check, %State{phase: :dormant} = state) do
    # Skip health checks when MCP is disabled
    {:noreply, state}
  end

  def handle_info(:health_check, state) do
    # Perform health check and update server states
    updated_servers = update_server_health(state.servers, state.started)

    # Detect and attempt to recover failed essential servers
    updated_state = %{state | servers: updated_servers}
    recovery_state = maybe_recover_essential_servers(updated_state)

    # Schedule next health check
    health_ref = schedule_health_check(state.health_check_interval || @health_check_interval)

    {:noreply, %{recovery_state | health_check_ref: health_ref}}
  end

  # Why: init/1 sets trap_exit, so every linked process that ends (the Task.async workers
  # of the external-servers phase, for one) delivers {:EXIT, pid, reason} here. Without a
  # catch-all that message raised FunctionClauseError and took the orchestrator down.
  def handle_info(msg, state) do
    Logger.debug(fn -> "[MCP.AutoBootOrchestrator] Ignoring message: #{inspect(msg)}" end)
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[MCP.AutoBootOrchestrator] Terminating: #{inspect(reason)}")

    if state.health_check_ref, do: Process.cancel_timer(state.health_check_ref)
    if state.startup_ref, do: Process.cancel_timer(state.startup_ref)

    # Attempt graceful shutdown
    stop_servers_gracefully(state)

    :ok
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp begin_boot(state) do
    Logger.info("[MCP.AutoBootOrchestrator] Starting all servers...")

    # Start with foundation phase
    updated_state = %{
      state
      | phase: :foundation,
        started_at: DateTime.utc_now(),
        errors: [],
        phoenix_wait_attempts: 0,
        health_check_ref: ensure_health_check(state)
    }

    # Schedule startup phases
    startup_ref = Process.send_after(self(), :execute_foundation_phase, 100)
    %{updated_state | startup_ref: startup_ref}
  end

  # Cancels the pending boot step and drops one that already fired into the mailbox, and a
  # queued :autoboot_start from init/1, which would otherwise begin a boot after the stop.
  defp cancel_boot_chain(ref) do
    if is_reference(ref), do: Process.cancel_timer(ref)
    flush_boot_steps()
    nil
  end

  defp flush_boot_steps do
    receive do
      step when step in [:autoboot_start | @boot_steps] -> flush_boot_steps()
    after
      0 -> :ok
    end
  end

  # TCP-probe localhost:4000. Returns :ready / :waiting / :timeout based on
  # connect success and attempts so far. TCP probe avoids Req+SSL startup
  # overhead — phoenix is up if the port is listening, full HTTP roundtrip
  # not needed.
  defp probe_phoenix_ready(attempts) when attempts >= @phoenix_wait_max_attempts, do: :timeout

  defp probe_phoenix_ready(_attempts) do
    case :gen_tcp.connect(
           ~c"localhost",
           @phoenix_probe_port,
           [:binary, active: false],
           @phoenix_probe_timeout
         ) do
      {:ok, sock} ->
        :gen_tcp.close(sock)
        :ready

      {:error, _reason} ->
        :waiting
    end
  end

  # Why PathGuard.project_root/0 and not File.cwd!/0: ServerManager reads the same file and
  # spawns stdio servers from the same root. With File.cwd!/0 here and PWD there, the two
  # could load different configurations (#2089), and a node started from an app directory
  # found no config at all.
  defp load_server_config(config_path) do
    full_path = Path.expand(config_path, PathGuard.project_root())

    case File.read(full_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"mcpServers" => _servers} = config} ->
            {:ok, config}

          {:ok, _} ->
            {:error, :invalid_config_format}

          {:error, reason} ->
            {:error, {:json_decode_error, reason}}
        end

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  defp initialize_server_states(config) do
    config["mcpServers"]
    |> Enum.map(fn {name, server_config} ->
      {name,
       %{
         name: name,
         config: server_config,
         status: :unknown,
         tier: determine_server_tier(server_config),
         priority: Map.get(server_config, "priority", 999),
         last_health_check: nil,
         errors: []
       }}
    end)
    |> Map.new()
  end

  defp determine_server_tier(%{"priority" => priority}) when priority <= 5, do: :essential
  defp determine_server_tier(%{"priority" => priority}) when priority <= 15, do: :important
  defp determine_server_tier(_), do: :optional

  defp execute_foundation_phase(state) do
    Logger.info(
      "[MCP.AutoBootOrchestrator] Phase 1: Foundation - Starting MCP Daemon infrastructure"
    )

    # Check if daemon is already running
    case Daemon.running?() do
      true ->
        Logger.info("[MCP.AutoBootOrchestrator] MCP Daemon already running")
        {:ok, %{state | phase: :foundation}}

      false ->
        # Start the daemon
        case start_mcp_daemon() do
          :ok ->
            Logger.info("[MCP.AutoBootOrchestrator] MCP Daemon started successfully")
            {:ok, %{state | phase: :foundation}}

          {:error, reason} ->
            Logger.error(
              "[MCP.AutoBootOrchestrator] Failed to start MCP Daemon: #{inspect(reason)}"
            )

            {:error, {:daemon_start_failed, reason}}
        end
    end
  end

  defp execute_priority_servers_phase(state) do
    Logger.info(
      "[MCP.AutoBootOrchestrator] Phase 2: Priority Servers - Starting essential HTTP servers"
    )

    priority_servers = get_servers_by_priority_range(state.servers, 1, 5)

    {attempted, result} = start_servers_sequentially(priority_servers)
    state = record_started(state, attempted)

    case result do
      :ok ->
        updated_servers = mark_servers_as_running(state.servers, Map.keys(priority_servers))
        {:ok, %{state | phase: :priority_servers, servers: updated_servers}}

      {:error, reason} ->
        {:error, {:priority_servers_failed, reason}, state}
    end
  end

  defp execute_external_servers_phase(state) do
    Logger.info("[MCP.AutoBootOrchestrator] Phase 3: External Servers - Starting stdio servers")

    external_servers = get_servers_by_priority_range(state.servers, 6, 20)

    # Start external servers in parallel (they can fail without blocking)
    attempted = start_servers_parallel(external_servers)
    state = record_started(state, attempted)

    # Update server states (some may have failed but that's OK for external servers)
    updated_servers =
      update_server_states_after_external_start(state.servers, Map.keys(external_servers))

    {:ok, %{state | phase: :external_servers, servers: updated_servers}}
  end

  defp execute_validation_phase(state) do
    Logger.info("[MCP.AutoBootOrchestrator] Phase 4: Validation - Health check all servers")

    # Perform comprehensive health check
    health_results = perform_comprehensive_health_check(state.servers)

    # Validate essential servers are healthy
    essential_servers = get_essential_server_names(state.config)
    essential_healthy = all_essential_servers_healthy?(health_results, essential_servers)

    if essential_healthy do
      updated_servers = merge_health_results(state.servers, health_results)
      {:ok, %{state | phase: :validation, servers: updated_servers}}
    else
      failed_essential = get_failed_essential_servers(health_results, essential_servers)
      {:error, {:essential_servers_unhealthy, failed_essential}}
    end
  end

  defp start_mcp_daemon do
    # Use the existing daemon infrastructure
    case Application.ensure_all_started(:prismatic_mcp) do
      {:ok, _} ->
        # EVOLUTION FIX: Non-blocking wait for daemon initialization using receive/after
        receive do
        after
          1000 -> :ok
        end

        case Daemon.running?() do
          true -> :ok
          false -> {:error, :daemon_not_responding}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_servers_by_priority_range(servers, min_priority, max_priority) do
    servers
    |> Enum.filter(fn {_name, config} ->
      priority = config.priority

      priority >= min_priority and priority <= max_priority and autoloadable?(config.config)
    end)
    |> Map.new()
  end

  # Returns the names it asked ServerManager to start, in order, with the phase result. A
  # halt still reports every name attempted up to and including the failing one.
  defp start_servers_sequentially(servers) do
    {attempted, result} =
      servers
      |> Enum.sort_by(fn {_name, config} -> config.priority end)
      |> Enum.reduce_while({[], :ok}, fn {name, _config}, {attempted, :ok} ->
        case start_individual_server(name) do
          :ok ->
            Logger.info("[MCP.AutoBootOrchestrator] Started server: #{name}")
            # Brief delay between starts
            receive do
            after
              500 -> :ok
            end

            {:cont, {[name | attempted], :ok}}

          {:error, reason} ->
            Logger.error(
              "[MCP.AutoBootOrchestrator] Failed to start server #{name}: #{inspect(reason)}"
            )

            {:halt, {[name | attempted], {:error, {name, reason}}}}
        end
      end)

    {Enum.reverse(attempted), result}
  end

  # Returns the names it asked ServerManager to start.
  defp start_servers_parallel(servers) do
    # Start servers in parallel using tasks
    servers
    |> Enum.map(fn {name, _config} ->
      Task.async(fn -> {name, start_individual_server(name)} end)
    end)
    |> Enum.map(fn task ->
      case Task.await(task, 10_000) do
        {name, :ok} ->
          Logger.info("[MCP.AutoBootOrchestrator] Started server: #{name}")
          name

        {name, {:error, reason}} ->
          Logger.warning(
            "[MCP.AutoBootOrchestrator] Failed to start external server #{name}: #{inspect(reason)}"
          )

          name
      end
    end)
  end

  defp record_started(state, names) do
    %{state | started: MapSet.union(state.started, MapSet.new(names))}
  end

  defp start_individual_server(name), do: start_server_safely(name)

  @doc """
  Asks the server manager to start a server and reduces every outcome, including a
  manager that raises or exits, to `:ok | {:error, reason}`.

  `Prismatic.MCP.ServerManager.start_server/1` is a `GenServer.call`, so its failures
  arrive as exits. That is a property of the callee, not of this function: one server's
  start must never be able to crash the orchestrator, whose restarts would take every
  managed server's bookkeeping with it. Exits and the listed exception types are
  therefore both turned into `{:error, _}`. `manager` exists so tests can prove that.
  """
  @spec start_server_safely(term(), module()) :: :ok | {:error, term()}
  def start_server_safely(name, manager \\ ServerManager) do
    guarded_start(name, fn -> name |> manager.start_server() |> normalize_start_result() end)
  end

  @doc """
  Starts a server that the health check judged failed, restarting it when its process
  is still alive.

  `ServerManager.start_server/1` refuses a live tracked port with
  `{:error, :already_running}`. For a boot phase that means the server is up. For
  recovery it means the server is alive but unhealthy, and treating the refusal as
  success would spend the whole recovery budget without one real restart, so recovery
  asks `ServerManager.restart_server/1` instead. Failures are contained exactly as in
  `start_server_safely/2`.
  """
  @spec recover_server(term(), module()) :: :ok | {:error, term()}
  def recover_server(name, manager \\ ServerManager) do
    guarded_start(name, fn ->
      case manager.start_server(name) do
        {:error, :already_running} ->
          name |> manager.restart_server() |> normalize_start_result()

        reply ->
          normalize_start_result(reply)
      end
    end)
  end

  defp guarded_start(name, start) do
    start.()
  rescue
    error in [ArgumentError, ErlangError, RuntimeError, KeyError, FunctionClauseError] ->
      Logger.error(
        "[MCP.AutoBootOrchestrator] Starting server #{inspect(name)} raised: " <>
          Exception.message(error)
      )

      {:error, {:exception, error}}
  catch
    :exit, reason -> {:error, {:exit, reason}}
  end

  defp mark_servers_as_running(servers, server_names) do
    Enum.reduce(server_names, servers, fn name, acc ->
      case Map.get(acc, name) do
        nil ->
          acc

        %{status: status} when status in @terminal_statuses ->
          acc

        server_config ->
          Map.put(acc, name, %{server_config | status: :running})
      end
    end)
  end

  defp update_server_states_after_external_start(servers, server_names) do
    # Check which servers actually started successfully
    Enum.reduce(server_names, servers, fn name, acc ->
      case Map.get(acc, name) do
        nil ->
          acc

        %{status: status} when status in @terminal_statuses ->
          acc

        server_config ->
          status =
            case check_server_health(name) do
              {:ok, _} -> :running
              {:error, _} -> :failed
            end

          Map.put(acc, name, %{server_config | status: status})
      end
    end)
  end

  defp perform_comprehensive_health_check(servers) do
    servers
    |> Enum.map(fn {name, _config} ->
      health_result = check_server_health(name)
      {name, health_result}
    end)
    |> Map.new()
  end

  defp check_server_health(server_name) do
    # Delegate to HealthAggregator with short timeout to prevent cascade
    case GenServer.call(HealthAggregator, {:check_server_health, server_name}, 2_000) do
      {:ok, health} -> {:ok, health}
      {:error, reason} -> {:error, reason}
    end
  rescue
    error -> {:error, error}
  catch
    :exit, {:timeout, _} -> {:error, :health_check_timeout}
    :exit, reason -> {:error, {:exit, reason}}
  end

  defp get_essential_server_names(config) do
    config["mcpServers"]
    |> Enum.filter(fn {_name, server_config} ->
      Map.get(server_config, "priority", 999) <= 5 and autoloadable?(server_config)
    end)
    |> Enum.map(fn {name, _config} -> name end)
  end

  defp all_essential_servers_healthy?(health_results, essential_servers) do
    Enum.all?(essential_servers, fn server_name ->
      case Map.get(health_results, server_name) do
        {:ok, _} -> true
        _ -> false
      end
    end)
  end

  defp get_failed_essential_servers(health_results, essential_servers) do
    Enum.filter(essential_servers, fn server_name ->
      case Map.get(health_results, server_name) do
        {:ok, _} -> false
        _ -> true
      end
    end)
  end

  defp merge_health_results(servers, health_results) do
    Enum.reduce(health_results, servers, fn {name, health_result}, acc ->
      case Map.get(acc, name) do
        nil ->
          acc

        %{status: status} when status in @terminal_statuses ->
          acc

        server_config ->
          status =
            case health_result do
              {:ok, _} -> :running
              {:error, _} -> :failed
            end

          updated_config = %{
            server_config
            | status: status,
              last_health_check: DateTime.utc_now()
          }

          Map.put(acc, name, updated_config)
      end
    end)
  end

  defp build_status(state) do
    essential_count = count_servers_by_tier(state.servers, :essential)
    important_count = count_servers_by_tier(state.servers, :important)
    optional_count = count_servers_by_tier(state.servers, :optional)

    essential_healthy = count_healthy_servers_by_tier(state.servers, :essential)
    important_healthy = count_healthy_servers_by_tier(state.servers, :important)
    optional_healthy = count_healthy_servers_by_tier(state.servers, :optional)

    uptime =
      if state.started_at do
        DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      else
        0
      end

    %{
      phase: state.phase,
      uptime_seconds: uptime,
      started_at: state.started_at,
      essential_healthy: essential_healthy == essential_count and essential_count > 0,
      servers: %{
        essential: %{total: essential_count, healthy: essential_healthy},
        important: %{total: important_count, healthy: important_healthy},
        optional: %{total: optional_count, healthy: optional_healthy}
      },
      server_details: build_server_details(state.servers),
      errors: state.errors
    }
  end

  defp count_servers_by_tier(servers, tier) do
    servers
    |> Enum.count(fn {_name, config} -> config.tier == tier end)
  end

  defp count_healthy_servers_by_tier(servers, tier) do
    servers
    |> Enum.count(fn {_name, config} ->
      config.tier == tier and config.status == :running
    end)
  end

  defp build_server_details(servers) do
    servers
    |> Enum.map(fn {name, config} ->
      {name,
       %{
         tier: config.tier,
         priority: config.priority,
         status: config.status,
         type: Map.get(config.config, "type", "unknown"),
         enabled: Map.get(config.config, "enabled", true),
         last_health_check: config.last_health_check
       }}
    end)
    |> Map.new()
  end

  defp aggregate_health(state) do
    # Combine orchestrator health with individual server health
    %{
      orchestrator: %{
        phase: state.phase,
        healthy: state.phase in [:ready, :validation],
        errors: state.errors
      },
      daemon: get_daemon_health(),
      servers: aggregate_server_health(state.servers)
    }
  end

  defp get_daemon_health do
    case Daemon.health() do
      {:ok, health} -> health
      {:error, reason} -> %{status: :unhealthy, error: reason}
    end
  end

  defp aggregate_server_health(servers) do
    servers
    |> Enum.map(fn {name, config} ->
      {name,
       %{
         status: config.status,
         tier: config.tier,
         last_check: config.last_health_check
       }}
    end)
    |> Map.new()
  end

  defp attempt_recovery(state) do
    Logger.info("[MCP.AutoBootOrchestrator] Attempting recovery of failed servers")

    failed_servers = get_failed_servers(state.servers, state.started)

    if Enum.empty?(failed_servers) do
      {:ok, state}
    else
      # Attempt individual server restarts first
      recovery_results = attempt_individual_server_recovery(failed_servers)

      # Update server states based on recovery results
      updated_servers = update_servers_after_recovery(state.servers, recovery_results)

      {:ok, %{state | servers: updated_servers}}
    end
  end

  # Why autoloadable?/1 here too: recovery runs for every failed server once any essential
  # one fails, so an opt-out honoured only by the boot phases is still spawned from here.
  # Why `started` too: recovery restarts what a boot phase started. A server nothing ever
  # asked to start is not this orchestrator's to spawn (#2089), whatever its status says.
  defp get_failed_servers(servers, started) do
    servers
    |> Enum.filter(fn {name, config} ->
      config.status == :failed and autoloadable?(config.config) and
        MapSet.member?(started, name)
    end)
    |> Enum.map(fn {name, config} -> {name, config.tier} end)
  end

  defp attempt_individual_server_recovery(failed_servers) do
    failed_servers
    |> Enum.map(fn {name, tier} ->
      Logger.info("[MCP.AutoBootOrchestrator] Attempting recovery for #{tier} server: #{name}")

      # Why: normalize_start_result/1 reports a skip as an error for the boot phases, but
      # for recovery a skip is terminal rather than one more failure to retry.
      result =
        case recover_server(name) do
          :ok -> :recovered
          {:error, {:skipped, missing_envs}} -> {:skipped, missing_envs}
          {:error, reason} -> {:failed, reason}
        end

      {name, result}
    end)
    |> Map.new()
  end

  defp update_servers_after_recovery(servers, recovery_results) do
    Enum.reduce(recovery_results, servers, fn {name, result}, acc ->
      case Map.get(acc, name) do
        nil ->
          acc

        server_config ->
          attempts = Map.get(server_config, :recovery_attempts, 0)
          {status, new_attempts} = recovery_outcome(name, result, attempts)

          updated =
            server_config
            |> Map.put(:status, status)
            |> Map.put(:recovery_attempts, new_attempts)

          Map.put(acc, name, updated)
      end
    end)
  end

  # Why a successful start still counts as an attempt: a start only proves that the port
  # opened (or, for HTTP servers, nothing at all). Resetting the counter here let a server
  # that starts and then dies be respawned on every health check forever. The counter is
  # reset by refresh_server_health/2 once a health check actually observes the server
  # healthy; a server that used up its budget without that is exhausted there.
  defp recovery_outcome(_name, :recovered, attempts), do: {:running, attempts + 1}

  defp recovery_outcome(name, {:skipped, missing_envs}, attempts) do
    Logger.info(
      "[MCP.AutoBootOrchestrator] Server '#{name}' marked :skipped — missing env " <>
        "#{Enum.join(missing_envs, ", ")} (skipIfMissingEnv). It will not be retried " <>
        "until orchestrator restart."
    )

    {:skipped, attempts}
  end

  defp recovery_outcome(name, {:failed, _reason}, attempts) do
    next = attempts + 1

    if next >= @max_recovery_attempts do
      log_exhausted(name, next)
      {:exhausted, next}
    else
      {:failed, next}
    end
  end

  defp log_exhausted(name, attempts) do
    Logger.info(
      "[MCP.AutoBootOrchestrator] Server '#{name}' marked :exhausted after #{attempts} " <>
        "recovery attempts without a healthy check — will not retry until orchestrator " <>
        "restart. Investigate npm package availability, required env vars, or backing " <>
        "service (e.g., phx.server) status."
    )
  end

  defp stop_servers_gracefully(state) do
    Logger.info("[MCP.AutoBootOrchestrator] Stopping all servers gracefully")

    # Stop servers in reverse priority order
    state.servers
    |> Enum.sort_by(fn {_name, config} -> -config.priority end)
    |> Enum.each(fn {name, _config} ->
      case ServerManager.stop_server(name) do
        :ok ->
          Logger.info("[MCP.AutoBootOrchestrator] Stopped server: #{name}")

        {:error, reason} ->
          Logger.warning("[MCP.AutoBootOrchestrator] Error stopping #{name}: #{inspect(reason)}")
      end

      # Brief delay between stops
      receive do
      after
        200 -> :ok
      end
    end)

    :ok
  end

  defp reset_server_states(servers) do
    servers
    |> Enum.map(fn {name, config} ->
      {name, %{config | status: :unknown, last_health_check: nil}}
    end)
    |> Map.new()
  end

  defp update_server_health(servers, started) do
    Map.new(servers, fn {name, config} ->
      {name, refresh_server_health(name, config, MapSet.member?(started, name))}
    end)
  end

  # Why terminal entries are returned untouched (no health call, no status change): this
  # function used to rewrite every status to :running/:failed, so an :exhausted server
  # became :failed again on the next tick and was retried forever.
  defp refresh_server_health(_name, %{status: status} = config, _started?)
       when status in @terminal_statuses,
       do: config

  # Why :not_started and not :failed: a never-started server always probes unhealthy, and
  # :failed is what arms recovery. That is how idle nodes used to spawn the fleet (#2089).
  defp refresh_server_health(name, config, false = _started?) do
    checked = %{config | last_health_check: DateTime.utc_now()}

    case probe_outcome(check_server_health(name)) do
      :healthy -> %{checked | status: :running}
      :inconclusive -> config
      :unhealthy -> %{checked | status: :not_started}
    end
  end

  defp refresh_server_health(name, config, true = _started?) do
    checked = %{config | last_health_check: DateTime.utc_now()}

    case probe_outcome(check_server_health(name)) do
      :healthy ->
        # Why Map.replace/3: an observed-healthy server earns its recovery budget back,
        # but entries that were never recovered keep their original shape.
        Map.replace(%{checked | status: :running}, :recovery_attempts, 0)

      :inconclusive ->
        config

      :unhealthy ->
        attempts = Map.get(config, :recovery_attempts, 0)

        if attempts >= @max_recovery_attempts do
          log_exhausted(name, attempts)
          %{checked | status: :exhausted}
        else
          %{checked | status: :failed}
        end
    end
  end

  defp maybe_recover_essential_servers(state) do
    # Check if any essential servers are failed and attempt automatic recovery.
    # Why only :failed arms recovery: :skipped and :exhausted are terminal (see
    # @terminal_statuses); an essential server in either state must not trigger a
    # recovery round for every other failed server on each tick.
    essential_servers = get_essential_server_names(state.config)

    failed_essential =
      Enum.filter(essential_servers, fn name ->
        case Map.get(state.servers, name) do
          %{status: :failed, tier: :essential} -> true
          _ -> false
        end
      end)

    if Enum.empty?(failed_essential) do
      state
    else
      Logger.warning(
        "[MCP.AutoBootOrchestrator] Essential servers failed, attempting auto-recovery: #{inspect(failed_essential)}"
      )

      {:ok, recovered_state} = attempt_recovery(state)
      recovered_state
    end
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  # Reuses a live timer, so a second start never adds a second health-check chain.
  defp ensure_health_check(%State{health_check_ref: ref}) when is_reference(ref), do: ref

  defp ensure_health_check(state),
    do: schedule_health_check(state.health_check_interval || @health_check_interval)

  defp cancel_health_check(nil), do: nil

  defp cancel_health_check(ref) do
    Process.cancel_timer(ref)

    # A timer that fired just before the cancel has already queued its message; drop it so
    # it cannot re-arm a chain after the stop.
    receive do
      :health_check -> nil
    after
      0 -> nil
    end
  end
end
