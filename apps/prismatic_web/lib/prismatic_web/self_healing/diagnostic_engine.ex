defmodule PrismaticWeb.SelfHealing.DiagnosticEngine do
  @moduledoc """
  Self-diagnostic engine that detects and reports system health issues.

  This module provides comprehensive system diagnostics including:
  - Database connectivity and migration status
  - Phoenix endpoint health
  - Port availability
  - Process health monitoring
  - Migration conflict detection
  """
  # Self-Healing Subsystem: DiagnosticEngine
  #
  # This module implements a modular, extensible diagnostic engine for Prismatic.
  # - Diagnostic checks are registered as modules implementing `diagnose/1`.
  # - Telemetry events are emitted for all diagnostic and healing actions.
  # - All critical startup failures (e.g., missing/undefined modules) are proactively detected and remediated.

  @typedoc """
  A diagnostic check module must implement the `diagnose/1` callback, which receives the current issues list and returns an updated list.
  """
  @type diagnostic_check :: module()

  @doc """
  Registry of diagnostic checks. Add new checks here to extend diagnostics.
  """
  @diagnostic_checks [
    __MODULE__.CriticalAppModuleCheck,
    __MODULE__.DatabaseConnectivityCheck,
    __MODULE__.PhoenixEndpointCheck,
    __MODULE__.PortAvailabilityCheck,
    __MODULE__.MigrationConflictsCheck,
    __MODULE__.DuplicateProcessesCheck,
    __MODULE__.CriticalProcessesCheck
  ]

  @doc """
  Emit Telemetry events for diagnostics and healing actions.
  """
  defp emit_telemetry(event, metadata) do
    :telemetry.execute([:prismatic, :self_healing, event], %{}, metadata)
  end


  @doc """
  Registry of diagnostic checks. Add new checks here to extend diagnostics.
  """
  @diagnostic_checks [
    __MODULE__.DatabaseConnectivityCheck,
    __MODULE__.PhoenixEndpointCheck,
    __MODULE__.PortAvailabilityCheck,
    __MODULE__.MigrationConflictsCheck,
    __MODULE__.DuplicateProcessesCheck,
    __MODULE__.CriticalProcessesCheck
  ]

  @doc """
  Emit Telemetry events for diagnostics and healing actions.
  """
  defp emit_telemetry(event, metadata) do
    :telemetry.execute([:prismatic, :self_healing, event], %{}, metadata)
  end

  use GenServer
  require Logger

  alias PrismaticWeb.SelfHealing.AutoHealer

  @diagnostic_interval 30_000  # 30 seconds
  @port_check_timeout 5_000    # 5 seconds

  defstruct [
    :last_check,
    :health_status,
    :detected_issues,
    :auto_heal_enabled
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status)
  end

  def run_diagnostics do
    GenServer.call(__MODULE__, :run_diagnostics, 30_000)
  end

  def enable_auto_healing do
    GenServer.cast(__MODULE__, :enable_auto_healing)
  end

  def disable_auto_healing do
    GenServer.cast(__MODULE__, :disable_auto_healing)
  end

  ## Server Implementation

  @impl true
  def init(opts) do
    auto_heal_enabled = Keyword.get(opts, :auto_heal_enabled, true)

    # Schedule periodic diagnostics
    :timer.send_interval(@diagnostic_interval, self(), :run_diagnostics)

    state = %__MODULE__{
      last_check: nil,
      health_status: :unknown,
      detected_issues: [],
      auto_heal_enabled: auto_heal_enabled
    }

    Logger.info("Self-healing diagnostic engine started")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    {:reply, %{
      status: state.health_status,
      last_check: state.last_check,
      issues: state.detected_issues,
      auto_heal_enabled: state.auto_heal_enabled
    }, state}
  end

  @impl true
  def handle_call(:run_diagnostics, _from, state) do
    {status, issues} = perform_comprehensive_diagnostics()

    new_state = %{state |
      last_check: DateTime.utc_now(),
      health_status: status,
      detected_issues: issues
    }

    # Trigger auto-healing if enabled and issues detected
    if state.auto_heal_enabled and status != :healthy do
      AutoHealer.heal_issues(issues)
    end

    {:reply, {status, issues}, new_state}
  end

  @impl true
  def handle_cast(:enable_auto_healing, state) do
    Logger.info("Auto-healing enabled")
    {:noreply, %{state | auto_heal_enabled: true}}
  end

  @impl true
  def handle_cast(:disable_auto_healing, state) do
    Logger.info("Auto-healing disabled")
    {:noreply, %{state | auto_heal_enabled: false}}
  end

  @impl true
  def handle_info(:run_diagnostics, state) do
    {status, issues} = perform_comprehensive_diagnostics()

    new_state = %{state |
      last_check: DateTime.utc_now(),
      health_status: status,
      detected_issues: issues
    }

    # Log status changes
    if state.health_status != status do
      Logger.info("Health status changed: #{state.health_status} -> #{status}")
    end

    # Trigger auto-healing if enabled and issues detected
    if state.auto_heal_enabled and status != :healthy and length(issues) > 0 do
      Logger.info("Auto-healing triggered for #{length(issues)} issues")
      AutoHealer.heal_issues(issues)
    end

    {:noreply, new_state}
  end

  ## Private Functions

  defp perform_comprehensive_diagnostics do
    # Run all registered diagnostic checks in order, passing the issues list through each
    issues =
      Enum.reduce(@diagnostic_checks, [], fn mod, acc ->
        try do
          mod.diagnose(acc)
        rescue
          error ->
            Logger.error("Diagnostic check #{inspect(mod)} failed: #{inspect(error)}")
            acc
        end
      end)

    # Determine overall health status
    status = case length(issues) do
      0 -> :healthy
      n when n <= 2 -> :degraded
      _ -> :critical
    end

    emit_telemetry(:diagnostics_run, %{status: status, issues: issues})
    {status, issues}
  end

  ## Diagnostic Check Modules

  defmodule CriticalAppModuleCheck do
    @moduledoc """
    Checks for missing, undefined, or failed critical application modules at startup.
    Diagnoses root cause and triggers remediation if needed.
    """
    @critical_modules [
      {Prismatic.MCP.Application, :start, 2}
      # Add other critical modules as needed
    ]

    def diagnose(issues) do
      Enum.reduce(@critical_modules, issues, fn {mod, fun, arity}, acc ->
        case Code.ensure_loaded?(mod) do
          true ->
            if function_exported?(mod, fun, arity) do
              acc
            else
              issue = %{
                type: :critical_module_undefined,
                severity: :critical,
                description: "Critical module #{inspect(mod)} is loaded but function #{fun}/#{arity} is undefined.",
                module: mod,
                function: fun,
                arity: arity,
                auto_heal: :remediate_critical_module
              }
              [issue | acc]
            end

          false ->
            # Try to diagnose root cause: missing code, failed compilation, artifact corruption
            mod_path = module_source_path(mod)
            mod_exists = mod_path && File.exists?(mod_path)
            compile_status =
              if mod_exists do
                try do
                  Code.compile_file(mod_path)
                  :compiled
                rescue
                  e -> {:compile_error, e}
                end
              else
                :not_found
              end

            issue = %{
              type: :critical_module_missing,
              severity: :critical,
              description: "Critical module #{inspect(mod)} is missing or failed to load.",
              module: mod,
              source_path: mod_path,
              source_exists: mod_exists,
              compile_status: compile_status,
              auto_heal: :remediate_critical_module
            }
            [issue | acc]
        end
      end)
    end

    defp module_source_path(mod) do
      path =
        mod
        |> Atom.to_string()
        |> String.trim_leading("Elixir.")
        |> String.replace(".", "/")
        |> then(&"lib/#{&1}.ex")
        |> Path.expand("apps/prismatic_mcp/")

      if File.exists?(path), do: path, else: nil
    end
  end

  defmodule DatabaseConnectivityCheck do
    @moduledoc "Checks database connectivity for Prismatic.Repo and PrismaticWeb.Repo."
    def diagnose(issues) do
      Logger.debug("Checking database connectivity for Prismatic.Repo and PrismaticWeb.Repo")
      try do
        repo1_result =
          try do
            Prismatic.Repo.query!("SELECT 1")
            :ok
          rescue
            e -> {:error, e}
          end
        Logger.debug("Prismatic.Repo connectivity result: #{inspect(repo1_result)}")

        repo2_result =
          try do
            PrismaticWeb.Repo.query!("SELECT 1")
            :ok
          rescue
            e -> {:error, e}
          end
        Logger.debug("PrismaticWeb.Repo connectivity result: #{inspect(repo2_result)}")

        if repo1_result == :ok and repo2_result == :ok do
          issues
        else
          error_info = %{
            prismatic_repo: repo1_result,
            prismatic_web_repo: repo2_result
          }
          issue = %{
            type: :database_connectivity,
            severity: :critical,
            description: "Database connectivity failed",
            error: inspect(error_info),
            auto_heal: :restart_repos
          }
          [issue | issues]
        end
      rescue
        error ->
          Logger.error("Exception in check_database_connectivity: #{inspect(error)}")
          issue = %{
            type: :database_connectivity,
            severity: :critical,
            description: "Database connectivity failed (outer rescue)",
            error: inspect(error),
            auto_heal: :restart_repos
          }
          [issue | issues]
      end
    end
  end

  defmodule PhoenixEndpointCheck do
    @moduledoc "Checks Phoenix endpoint process and TCP health."
    def diagnose(issues) do
      Logger.debug("Checking Phoenix endpoint process status")
      try do
        endpoint_pid = Process.whereis(PrismaticWeb.Endpoint)
        Logger.debug("PrismaticWeb.Endpoint PID: #{inspect(endpoint_pid)}")
        case endpoint_pid do
          nil ->
            issue = %{
              type: :phoenix_endpoint_down,
              severity: :critical,
              description: "Phoenix endpoint not running",
              auto_heal: :restart_endpoint
            }
            [issue | issues]

          pid when is_pid(pid) ->
            # Perform a TCP health check on port 4000
            case :gen_tcp.connect('localhost', 4000, [], 5_000) do
              {:ok, socket} ->
                :gen_tcp.close(socket)
                issues

              {:error, _reason} ->
                issue = %{
                  type: :phoenix_endpoint_unresponsive,
                  severity: :critical,
                  description: "Phoenix endpoint process running but not accepting connections on port 4000",
                  auto_heal: :restart_endpoint
                }
                [issue | issues]
            end
        end
      rescue
        error ->
          Logger.error("Exception in check_phoenix_endpoint: #{inspect(error)}")
          issue = %{
            type: :phoenix_endpoint_error,
            severity: :critical,
            description: "Phoenix endpoint check failed",
            error: inspect(error),
            auto_heal: :restart_endpoint
          }
          [issue | issues]
      end
    end
  end

  defmodule PortAvailabilityCheck do
    @moduledoc "Checks if port 4000 is available and accepting connections."
    def diagnose(issues) do
      case :gen_tcp.connect('localhost', 4000, [], 5_000) do
        {:ok, socket} ->
          :gen_tcp.close(socket)
          issues

        {:error, :econnrefused} ->
          issue = %{
            type: :port_not_listening,
            severity: :critical,
            description: "Port 4000 not accepting connections",
            auto_heal: :restart_endpoint
          }
          [issue | issues]

        {:error, reason} ->
          issue = %{
            type: :port_check_failed,
            severity: :warning,
            description: "Port check failed: #{reason}",
            auto_heal: :investigate_network
          }
          [issue | issues]
      end
    end
  end

  defmodule MigrationConflictsCheck do
    @moduledoc "Checks for duplicate migration files between Prismatic and PrismaticWeb."
    def diagnose(issues) do
      try do
        prismatic_migrations = PrismaticWeb.SelfHealing.DiagnosticEngine.list_migration_files("apps/prismatic/priv/repo/migrations")
        web_migrations = PrismaticWeb.SelfHealing.DiagnosticEngine.list_migration_files("apps/prismatic_web/priv/repo/migrations")

        conflicts = PrismaticWeb.SelfHealing.DiagnosticEngine.find_table_conflicts(prismatic_migrations, web_migrations)

        case conflicts do
          [] -> issues
          conflicts ->
            issue = %{
              type: :migration_conflicts,
              severity: :critical,
              description: "Duplicate table migrations detected",
              conflicts: conflicts,
              auto_heal: :resolve_migration_conflicts
            }
            [issue | issues]
        end
      rescue
        error ->
          issue = %{
            type: :migration_check_failed,
            severity: :warning,
            description: "Migration conflict check failed",
            error: inspect(error)
          }
          [issue | issues]
      end
    end
  end

  defmodule DuplicateProcessesCheck do
    @moduledoc "Checks for multiple Phoenix server processes."
    def diagnose(issues) do
      try do
        {output, 0} = System.cmd("ps", ["aux"])

        phoenix_processes =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "mix phx.server"))
          |> length()

        if phoenix_processes > 1 do
          issue = %{
            type: :duplicate_processes,
            severity: :warning,
            description: "Multiple Phoenix server processes detected",
            count: phoenix_processes,
            auto_heal: :kill_duplicate_processes
          }
          [issue | issues]
        else
          issues
        end
      rescue
        error ->
          issue = %{
            type: :process_check_failed,
            severity: :warning,
            description: "Process check failed",
            error: inspect(error)
          }
          [issue | issues]
      end
    end
  end

  defmodule CriticalProcessesCheck do
    @moduledoc "Checks if critical processes are running."
    def diagnose(issues) do
      critical_processes = [
        PrismaticWeb.Endpoint,
        PrismaticWeb.Metrics.Collector,
        Prismatic.PubSub
      ]

      down_processes =
        critical_processes
        |> Enum.filter(fn process ->
          case Process.whereis(process) do
            nil -> true
            _pid -> false
          end
        end)

      case down_processes do
        [] -> issues
        down ->
          issue = %{
            type: :critical_processes_down,
            severity: :critical,
            description: "Critical processes not running",
            processes: down,
            auto_heal: :restart_critical_processes
          }
          [issue | issues]
      end
    end
  end

  defp list_migration_files(path) do
    case File.ls(path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".exs"))
        |> Enum.map(&Path.join(path, &1))

      {:error, _} -> []
    end
  end

  defp find_table_conflicts(prismatic_migrations, web_migrations) do
    prismatic_tables = extract_table_names(prismatic_migrations)
    web_tables = extract_table_names(web_migrations)

    MapSet.intersection(prismatic_tables, web_tables)
    |> MapSet.to_list()
  end

  defp extract_table_names(migration_files) do
    migration_files
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          Regex.scan(~r/create table\(:(\w+)/, content, capture: :all_but_first)
          |> List.flatten()

        {:error, _} -> []
      end
    end)
    |> MapSet.new()
  end
end
