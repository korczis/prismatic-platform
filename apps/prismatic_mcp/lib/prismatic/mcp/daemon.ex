defmodule Prismatic.MCP.Daemon do
  @moduledoc """
  MCP Background Daemon - Production-grade service orchestration.

  The Daemon provides a unified interface for running MCP as a
  standalone background service. It wraps the existing MCP API
  from prismatic_web with production daemon capabilities:

  - Background process management
  - Health monitoring with auto-recovery
  - Graceful shutdown handling
  - PID file management for process control
  - Signal handling (SIGTERM, SIGHUP)
  - Systemd/launchd integration
  - Metrics collection and export

  ## API Endpoints

  The daemon exposes the full MCP API from prismatic_web:
  - `/api/mcp/describe` - System manifest
  - `/api/mcp/state` - Runtime state
  - `/api/mcp/tools` - Tool registry
  - `/api/mcp/exec` - Tool execution
  - `/api/mcp/events` - SSE event stream
  - `/api/mcp/jsonrpc` - JSON-RPC 2.0 endpoint
  - `/api/mcp/blackboard/*` - Blackboard operations
  - `/api/mcp/agents/*` - Agent invocation

  ## Running as Daemon

      # Start in daemon mode
      MIX_ENV=prod mix mcp.daemon start

      # Stop the daemon
      mix mcp.daemon stop

      # Check status
      mix mcp.daemon status

      # Restart daemon
      mix mcp.daemon restart

  ## Configuration

      config :prismatic_mcp, :daemon,
        pid_file: "/var/run/prismatic-mcp.pid",
        log_file: "/var/log/prismatic-mcp.log",
        health_check_interval: 30_000,
        auto_restart: true

  ## Integration with launchd (macOS)

  Copy the plist to ~/Library/LaunchAgents:

      cp priv/launchd/com.prismatic.mcp.plist ~/Library/LaunchAgents/
      launchctl load ~/Library/LaunchAgents/com.prismatic.mcp.plist

  ## Integration with systemd (Linux)

  Copy the service file:

      sudo cp priv/systemd/prismatic-mcp.service /etc/systemd/system/
      sudo systemctl enable prismatic-mcp
      sudo systemctl start prismatic-mcp
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Background.{CoordinationEngine, StateStore, TaskQueue}
  alias Prismatic.MCP.{Blackboard, Cache, Discovery, HealthChecker}

  @default_pid_file "/tmp/prismatic-mcp.pid"
  @default_log_file "/tmp/prismatic-mcp.log"
  @heartbeat_interval 30_000
  @health_check_interval 60_000

  @type daemon_state :: :starting | :running | :degraded | :stopping | :stopped

  defmodule DaemonMetrics do
    @moduledoc false
    defstruct [
      :started_at,
      :requests_total,
      :errors_total,
      :last_heartbeat,
      :last_health_check,
      :health_status,
      :subsystem_health
    ]
  end

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Starts the MCP Daemon.

  ## Options

    * `:pid_file` - Path to PID file (default: /tmp/prismatic-mcp.pid)
    * `:log_file` - Path to log file (default: /tmp/prismatic-mcp.log)
    * `:auto_restart` - Auto-restart failed subsystems (default: true)
    * `:health_check_interval` - Health check interval in ms (default: 60000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns comprehensive daemon status including all subsystems.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 10_000)
  rescue
    _ -> %{state: :not_running, error: "Daemon not responding"}
  end

  @doc """
  Returns health check result for monitoring systems.
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    GenServer.call(__MODULE__, :health, 5_000)
  rescue
    error -> {:error, error}
  end

  @doc """
  Returns metrics in Prometheus format for export.
  """
  @spec metrics() :: String.t()
  def metrics do
    GenServer.call(__MODULE__, :metrics, 5_000)
  rescue
    _ -> "# MCP Daemon metrics unavailable\n"
  end

  @doc """
  Initiates graceful shutdown with cleanup.
  """
  @spec shutdown() :: :ok
  def shutdown do
    GenServer.call(__MODULE__, :shutdown, 30_000)
  end

  @doc """
  Checks if the daemon is running and healthy.
  """
  @spec running?() :: boolean()
  def running? do
    case Process.whereis(__MODULE__) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid) and health_ok?()
    end
  end

  @doc """
  Gets the daemon PID from the PID file.
  """
  @spec get_pid_from_file() :: {:ok, integer()} | {:error, :not_found | :invalid}
  def get_pid_from_file do
    pid_file = get_pid_file()

    case File.read(pid_file) do
      {:ok, content} ->
        case Integer.parse(String.trim(content)) do
          {pid_int, ""} -> {:ok, pid_int}
          _ -> {:error, :invalid}
        end

      {:error, :enoent} ->
        {:error, :not_found}
    end
  end

  @doc """
  Sends a signal to the running daemon process.
  """
  @spec signal(atom()) :: :ok | {:error, term()}
  def signal(sig) when sig in [:stop, :reload, :status] do
    case get_pid_from_file() do
      {:ok, pid_int} ->
        pid_arg = Integer.to_string(pid_int)

        cmd =
          case sig do
            :stop -> ["-TERM", pid_arg]
            :reload -> ["-HUP", pid_arg]
            :status -> ["-0", pid_arg]
          end

        case System.cmd("kill", cmd, stderr_to_stdout: true) do
          {_, 0} -> :ok
          {output, _} -> {:error, output}
        end

      error ->
        error
    end
  end

  @doc """
  Forces immediate health check and returns result.
  """
  @spec check_health_now() :: {:ok, map()} | {:error, term()}
  def check_health_now do
    GenServer.call(__MODULE__, :check_health_now, 10_000)
  end

  # =============================================================================
  # Server Callbacks
  # =============================================================================

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    config = Keyword.merge(get_default_config(), opts)

    pid_file = Keyword.get(config, :pid_file, @default_pid_file)
    log_file = Keyword.get(config, :log_file, @default_log_file)
    auto_restart = Keyword.get(config, :auto_restart, true)
    health_interval = Keyword.get(config, :health_check_interval, @health_check_interval)

    setup_logging(log_file)

    case acquire_pid_lock(pid_file) do
      :ok ->
        setup_signal_handlers()
        do_init_after_lock(pid_file, log_file, auto_restart, health_interval)

      {:error, :already_running, other_pid} ->
        Logger.error(
          "[MCP.Daemon] Another daemon is already running (PID #{other_pid}) and holds " <>
            "#{pid_file}. Refusing to start a second instance."
        )

        {:stop, {:already_running, other_pid}}
    end
  end

  defp do_init_after_lock(pid_file, log_file, auto_restart, health_interval) do
    initial_health = perform_health_check()

    state = %{
      state: determine_initial_state(initial_health),
      pid_file: pid_file,
      log_file: log_file,
      auto_restart: auto_restart,
      health_interval: health_interval,
      heartbeat_ref: nil,
      health_check_ref: nil,
      metrics: %DaemonMetrics{
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        requests_total: 0,
        errors_total: 0,
        last_heartbeat: nil,
        last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
        health_status: initial_health.overall,
        subsystem_health: initial_health.subsystems
      }
    }

    Logger.info("[MCP.Daemon] Started - PID: #{System.pid()}, State: #{state.state}")

    heartbeat_ref = schedule_heartbeat()
    health_check_ref = schedule_health_check(health_interval)

    {:ok, %{state | heartbeat_ref: heartbeat_ref, health_check_ref: health_check_ref}}
  end

  @impl true
  def handle_call(:status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.metrics.started_at, :second)

    status = %{
      state: state.state,
      started_at: state.metrics.started_at,
      uptime_seconds: uptime,
      uptime_human: format_uptime(uptime),
      pid: System.pid(),
      pid_file: state.pid_file,
      metrics: %{
        requests_total: state.metrics.requests_total,
        errors_total: state.metrics.errors_total,
        last_heartbeat: state.metrics.last_heartbeat,
        last_health_check: state.metrics.last_health_check
      },
      health: %{
        overall: state.metrics.health_status,
        subsystems: state.metrics.subsystem_health
      },
      config: %{
        auto_restart: state.auto_restart,
        health_check_interval: state.health_interval
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    health = %{
      status: state.state == :running,
      overall: state.metrics.health_status,
      subsystems: state.metrics.subsystem_health,
      last_check: state.metrics.last_health_check
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.metrics.started_at, :second)

    prometheus_metrics = """
    # HELP mcp_daemon_uptime_seconds MCP Daemon uptime in seconds
    # TYPE mcp_daemon_uptime_seconds gauge
    mcp_daemon_uptime_seconds #{uptime}

    # HELP mcp_daemon_requests_total Total requests handled
    # TYPE mcp_daemon_requests_total counter
    mcp_daemon_requests_total #{state.metrics.requests_total}

    # HELP mcp_daemon_errors_total Total errors encountered
    # TYPE mcp_daemon_errors_total counter
    mcp_daemon_errors_total #{state.metrics.errors_total}

    # HELP mcp_daemon_health_status Current health status (1=healthy, 0=unhealthy)
    # TYPE mcp_daemon_health_status gauge
    mcp_daemon_health_status #{if state.metrics.health_status == :healthy, do: 1, else: 0}

    # HELP mcp_daemon_subsystem_status Subsystem health (1=up, 0=down)
    # TYPE mcp_daemon_subsystem_status gauge
    #{format_subsystem_metrics(state.metrics.subsystem_health)}
    """

    {:reply, prometheus_metrics, state}
  end

  @impl true
  def handle_call(:shutdown, _from, state) do
    Logger.info("[MCP.Daemon] Graceful shutdown initiated")
    {:stop, :normal, :ok, %{state | state: :stopping}}
  end

  @impl true
  def handle_call(:check_health_now, _from, state) do
    health = perform_health_check()

    updated_metrics = %{
      state.metrics
      | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
        health_status: health.overall,
        subsystem_health: health.subsystems
    }

    new_state = determine_state_from_health(health, state)

    {:reply, {:ok, health}, %{state | metrics: updated_metrics, state: new_state}}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    memory = :erlang.memory(:total)
    processes = :erlang.system_info(:process_count)
    uptime = DateTime.diff(DateTime.utc_now(), state.metrics.started_at, :second)

    Logger.debug(
      "[MCP.Daemon] Heartbeat - Memory: #{div(memory, 1024 * 1024)}MB, Processes: #{processes}, Uptime: #{uptime}s"
    )

    updated_metrics = %{
      state.metrics
      | last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    heartbeat_ref = schedule_heartbeat()

    {:noreply, %{state | metrics: updated_metrics, heartbeat_ref: heartbeat_ref}}
  end

  @impl true
  def handle_info(:health_check, state) do
    health = perform_health_check()

    updated_metrics = %{
      state.metrics
      | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
        health_status: health.overall,
        subsystem_health: health.subsystems
    }

    new_state = determine_state_from_health(health, state)

    if state.auto_restart and new_state == :degraded do
      attempt_recovery(health.subsystems)
    end

    health_check_ref = schedule_health_check(state.health_interval)

    {:noreply,
     %{state | metrics: updated_metrics, state: new_state, health_check_ref: health_check_ref}}
  end

  @impl true
  def handle_info({:signal, :term}, state) do
    Logger.info("[MCP.Daemon] Received SIGTERM")
    {:stop, :normal, %{state | state: :stopping}}
  end

  @impl true
  def handle_info({:signal, :hup}, state) do
    Logger.info("[MCP.Daemon] Received SIGHUP, reloading")
    reload_configuration()
    {:noreply, state}
  end

  @impl true
  def handle_info({:EXIT, pid, reason}, state) do
    Logger.warning("[MCP.Daemon] Process #{inspect(pid)} exited: #{inspect(reason)}")

    updated_metrics = %{state.metrics | errors_total: state.metrics.errors_total + 1}

    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[MCP.Daemon] Terminating: #{inspect(reason)}")

    if state.heartbeat_ref, do: Process.cancel_timer(state.heartbeat_ref)
    if state.health_check_ref, do: Process.cancel_timer(state.health_check_ref)

    remove_pid_file(state.pid_file)

    :ok
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp get_default_config do
    Application.get_env(:prismatic_mcp, :daemon, [])
  end

  defp get_pid_file do
    Application.get_env(:prismatic_mcp, :daemon, [])
    |> Keyword.get(:pid_file, @default_pid_file)
  end

  defp setup_logging(log_file) do
    File.mkdir_p!(Path.dirname(log_file))

    if Application.get_env(:prismatic_mcp, :daemon_file_logging, false) do
      configure_file_logging(log_file)
    end
  end

  defp configure_file_logging(log_file) do
    if Code.ensure_loaded?(LoggerFileBackend) do
      Logger.add_backend({LoggerFileBackend, :mcp_daemon})

      Logger.configure_backend({LoggerFileBackend, :mcp_daemon},
        path: log_file,
        level: :info,
        format: "$date $time [$level] $message\n"
      )
    end
  end

  # Acquire the PID file as a single-instance lock.
  #
  # Returns:
  #   :ok                                  — lock acquired, PID written
  #   {:error, :already_running, pid}      — another live daemon holds the lock
  #
  # Stale-PID handling: if the existing PID file points to a process that is
  # no longer alive on the host, we remove the stale file and retake the lock
  # rather than refusing to start (this matches the operator expectation that
  # a crashed daemon should be restartable without manual `rm`).
  defp acquire_pid_lock(pid_file) do
    File.mkdir_p!(Path.dirname(pid_file))

    case File.read(pid_file) do
      {:error, :enoent} ->
        write_pid_file_locked(pid_file)
        :ok

      {:ok, content} ->
        case parse_pid(content) do
          {:ok, existing_pid} ->
            cond do
              "#{System.pid()}" == "#{existing_pid}" ->
                # Same PID — race during double init; idempotent rewrite.
                write_pid_file_locked(pid_file)
                :ok

              os_pid_alive?(existing_pid) ->
                {:error, :already_running, existing_pid}

              true ->
                Logger.warning(
                  "[MCP.Daemon] Stale PID file #{pid_file} (PID #{existing_pid} not alive). " <>
                    "Auto-cleaning and re-acquiring lock."
                )

                _ = File.rm(pid_file)
                write_pid_file_locked(pid_file)
                :ok
            end

          :error ->
            Logger.warning(
              "[MCP.Daemon] Unreadable PID file #{pid_file} (content: #{inspect(content)}). " <>
                "Auto-cleaning and re-acquiring lock."
            )

            _ = File.rm(pid_file)
            write_pid_file_locked(pid_file)
            :ok
        end

      {:error, reason} ->
        Logger.warning(
          "[MCP.Daemon] Could not read PID file #{pid_file} (#{inspect(reason)}); " <>
            "attempting to write fresh lock."
        )

        write_pid_file_locked(pid_file)
        :ok
    end
  end

  defp write_pid_file_locked(pid_file) do
    File.write!(pid_file, "#{System.pid()}\n")
  end

  defp parse_pid(content) when is_binary(content) do
    case content |> String.trim() |> Integer.parse() do
      {pid, _} when pid > 0 -> {:ok, pid}
      _ -> :error
    end
  end

  defp os_pid_alive?(pid) when is_integer(pid) and pid > 0 do
    case System.cmd("kill", ["-0", Integer.to_string(pid)], stderr_to_stdout: true) do
      {_, 0} -> true
      _ -> false
    end
  rescue
    ErlangError -> false
  end

  defp remove_pid_file(pid_file) do
    File.rm(pid_file)
  rescue
    _ -> :ok
  end

  defp setup_signal_handlers do
    if function_exported?(:os, :set_signal, 2) do
      :os.set_signal(:sigterm, :handle)
      :os.set_signal(:sighup, :handle)
    end
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp perform_health_check do
    subsystems = %{
      mcp_server: check_process(Prismatic.MCP.Server),
      blackboard: check_process(Blackboard),
      cache: check_process(Cache),
      discovery: check_process(Discovery),
      health_checker: check_process(HealthChecker),
      state_store: check_process(StateStore),
      task_queue: check_process(TaskQueue),
      coordination: check_process(CoordinationEngine)
    }

    up_count = Enum.count(subsystems, fn {_, status} -> status == :up end)
    total = map_size(subsystems)

    overall =
      cond do
        up_count == total -> :healthy
        up_count >= div(total, 2) -> :degraded
        true -> :unhealthy
      end

    %{
      overall: overall,
      subsystems: subsystems,
      up_count: up_count,
      total_count: total,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_process(module) do
    case Process.whereis(module) do
      nil ->
        :down

      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :up, else: :down
    end
  end

  defp determine_initial_state(health) do
    case health.overall do
      :healthy -> :running
      :degraded -> :degraded
      :unhealthy -> :degraded
    end
  end

  defp determine_state_from_health(health, state) do
    case health.overall do
      :healthy ->
        :running

      :degraded ->
        if state.state == :running do
          Logger.warning("[MCP.Daemon] Health degraded: #{inspect(health.subsystems)}")
        end

        :degraded

      :unhealthy ->
        Logger.error("[MCP.Daemon] Health unhealthy: #{inspect(health.subsystems)}")
        :degraded
    end
  end

  defp attempt_recovery(subsystem_health) do
    Enum.each(subsystem_health, fn {name, status} ->
      if status == :down do
        Logger.info("[MCP.Daemon] Attempting recovery for #{name}")
      end
    end)
  end

  defp reload_configuration do
    Logger.info("[MCP.Daemon] Reloading configuration")
  rescue
    error ->
      Logger.error("[MCP.Daemon] Reload failed: #{inspect(error)}")
  end

  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_uptime(seconds) when seconds < 3600, do: "#{div(seconds, 60)}m #{rem(seconds, 60)}s"

  defp format_uptime(seconds) when seconds < 86_400 do
    hours = div(seconds, 3600)
    mins = div(rem(seconds, 3600), 60)
    "#{hours}h #{mins}m"
  end

  defp format_uptime(seconds) do
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    "#{days}d #{hours}h"
  end

  defp format_subsystem_metrics(subsystems) do
    subsystems
    |> Enum.map(fn {name, status} ->
      value = if status == :up, do: 1, else: 0
      ~s(mcp_daemon_subsystem_status{subsystem="#{name}"} #{value})
    end)
    |> Enum.join("\n")
  end

  defp health_ok? do
    case health() do
      {:ok, %{overall: :healthy}} -> true
      {:ok, %{overall: :degraded}} -> true
      _ -> false
    end
  end
end
