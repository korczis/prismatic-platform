defmodule PrismaticWeb.SelfHealing.AutoHealer do
  @moduledoc """
  Auto-healing system that automatically fixes detected issues.

  This module implements self-healing capabilities for common system issues:
  - Database connectivity problems
  - Phoenix endpoint failures
  - Migration conflicts
  - Process management
  - Port binding issues
  """

  @typedoc """
  A healing strategy module must implement the `heal/1` callback, which receives an issue map and returns :success, :failure, or :skipped.
  """
  @type healing_strategy :: module()

  @doc """
  Registry of healing strategies. Add new strategies here to extend auto-healing.
  """
  @healing_strategies %{
    restart_repos: __MODULE__.DatabaseConnectivity,
    restart_endpoint: __MODULE__.PhoenixEndpoint,
    resolve_migration_conflicts: __MODULE__.MigrationConflicts,
    kill_duplicate_processes: __MODULE__.DuplicateProcesses,
    restart_critical_processes: __MODULE__.CriticalProcesses,
    investigate_network: __MODULE__.NetworkIssues,
    remediate_critical_module: __MODULE__.CriticalModuleRemediation
  }


  @doc """
  Registry of healing strategies. Add new strategies here to extend auto-healing.
  """
  @healing_strategies %{
    restart_repos: __MODULE__.DatabaseConnectivity,
    restart_endpoint: __MODULE__.PhoenixEndpoint,
    resolve_migration_conflicts: __MODULE__.MigrationConflicts,
    kill_duplicate_processes: __MODULE__.DuplicateProcesses,
    restart_critical_processes: __MODULE__.CriticalProcesses,
    investigate_network: __MODULE__.NetworkIssues
  }

  require Logger

  @doc """
  Heals a list of detected issues automatically.
  """
  def heal_issues(issues) when is_list(issues) do
    Logger.info("Starting auto-healing for #{length(issues)} issues")

    results =
      issues
      |> Enum.map(&heal_issue/1)
      |> Enum.filter(& &1 != :skipped)

    success_count = Enum.count(results, &(&1 == :success))
    failure_count = Enum.count(results, &(&1 == :failure))

    Logger.info("Auto-healing completed: #{success_count} successes, #{failure_count} failures")

    %{
      total: length(issues),
      success: success_count,
      failure: failure_count,
      results: results
    }
  end

  @doc """
  Heals a single issue based on its type and auto_heal strategy.
  """
  def heal_issue(%{type: type, auto_heal: strategy} = issue) do
    Logger.info("Healing issue: #{type} with strategy: #{strategy}")

    # Look up strategy module in registry
    strategy_mod = Map.get(@healing_strategies, strategy)

    cond do
      is_atom(strategy_mod) and function_exported?(strategy_mod, :heal, 1) ->
        try do
          strategy_mod.heal(issue)
        rescue
          error ->
            Logger.error("Healing strategy #{inspect(strategy_mod)} failed: #{inspect(error)}")
            :failure
        end

      true ->
        Logger.warning("Unknown or unimplemented healing strategy: #{strategy}")
        :skipped
    end
  end

  def heal_issue(issue) do
    Logger.warning("Issue has no auto_heal strategy: #{inspect(issue)}")
    :skipped
  end

  ## Healing Strategy Modules

  defmodule CriticalModuleRemediation do
    @moduledoc """
    Remediates missing or undefined critical application modules at startup.
    Attempts recompile, redeploy, and fallback logic with retries and escalation.
    """
    @max_retries 2

    def heal(%{module: mod, source_path: source, source_exists: true, compile_status: :compiled} = issue) do
      # Module source exists and compiles, but module is not loaded: try loading
      Logger.error("Critical module #{inspect(mod)} source exists and compiles, but is not loaded. Attempting to load and start application.")
      try_load_and_start(mod, 0)
    end

    def heal(%{module: mod, source_path: source, source_exists: true, compile_status: {:compile_error, error}} = issue) do
      Logger.error("Critical module #{inspect(mod)} source exists but failed to compile: #{inspect(error)}. Attempting to recompile.")
      recompile_and_retry(mod, source, 0)
    end

    def heal(%{module: mod, source_path: source, source_exists: false} = issue) do
      Logger.error("Critical module #{inspect(mod)} source file missing (expected at #{inspect(source)}). Attempting redeploy or rollback.")
      redeploy_or_rollback(mod, 0)
    end

    def heal(%{type: :critical_module_undefined, module: mod, function: fun, arity: arity}) do
      Logger.error("Critical module #{inspect(mod)} is loaded but function #{fun}/#{arity} is undefined. Attempting recompile.")
      recompile_and_retry(mod, nil, 0)
    end

    def heal(_issue) do
      Logger.error("Unknown critical module remediation scenario. Escalating to operator.")
      escalate()
      :failure
    end

    defp try_load_and_start(mod, retry) when retry <= @max_retries do
      try do
        :code.purge(mod)
        :code.load_file(mod)
        Logger.info("Loaded module #{inspect(mod)}. Attempting to start application if applicable.")
        app = app_for_module(mod)
        if app, do: Application.ensure_all_started(app)
        :success
      rescue
        error ->
          Logger.error("Failed to load/start module #{inspect(mod)}: #{inspect(error)}")
          if retry < @max_retries, do: try_load_and_start(mod, retry + 1), else: escalate()
          :failure
      end
    end

    defp recompile_and_retry(mod, source, retry) when retry <= @max_retries do
      try do
        if source, do: Code.compile_file(source)
        :code.purge(mod)
        :code.load_file(mod)
        Logger.info("Recompiled and loaded module #{inspect(mod)}. Attempting to start application if applicable.")
        app = app_for_module(mod)
        if app, do: Application.ensure_all_started(app)
        :success
      rescue
        error ->
          Logger.error("Failed to recompile/load module #{inspect(mod)}: #{inspect(error)}")
          if retry < @max_retries, do: recompile_and_retry(mod, source, retry + 1), else: escalate()
          :failure
      end
    end

    defp redeploy_or_rollback(mod, retry) when retry <= @max_retries do
      # Placeholder: In production, trigger CI/CD redeploy or rollback to last working artifact
      Logger.error("Attempting redeploy or rollback for missing module #{inspect(mod)} (retry #{retry})")
      # Simulate redeploy/rollback logic here
      if retry < @max_retries, do: redeploy_or_rollback(mod, retry + 1), else: escalate()
      :failure
    end

    defp escalate do
      Logger.critical("Automated remediation failed for critical module. Escalating to operator and preventing server from entering inconsistent state.")
      # Optionally: send alert, halt system, or trigger external escalation
      :failure
    end

    defp app_for_module(mod) do
      # Map module to OTP app atom if possible
      cond do
        to_string(mod) =~ "Prismatic.MCP" -> :prismatic_mcp
        true -> nil
      end
    end
  end

  defmodule DatabaseConnectivity do
    @moduledoc "Heals database connectivity issues by restarting Ecto and testing repo connections."
    def heal(issue) do
      Logger.info("Healing database connectivity issue")
      Logger.debug("Current running applications: #{inspect(Application.started_applications())}")

      try do
        # Try to restart repos
        Logger.debug("Stopping :ecto application")
        stop_result = Application.stop(:ecto)
        Logger.debug("Result of Application.stop(:ecto): #{inspect(stop_result)}")
        :timer.sleep(1000)
        Logger.debug("Starting :ecto application")
        start_result = Application.start(:ecto)
        Logger.debug("Result of Application.start(:ecto): #{inspect(start_result)}")

        # Test connectivity
        Logger.debug("Testing Prismatic.Repo connectivity")
        repo1_result =
          try do
            Prismatic.Repo.query!("SELECT 1")
            :ok
          rescue
            e -> {:error, e}
          end
        Logger.debug("Prismatic.Repo connectivity result: #{inspect(repo1_result)}")

        Logger.debug("Testing PrismaticWeb.Repo connectivity")
        repo2_result =
          try do
            PrismaticWeb.Repo.query!("SELECT 1")
            :ok
          rescue
            e -> {:error, e}
          end
        Logger.debug("PrismaticWeb.Repo connectivity result: #{inspect(repo2_result)}")

        if repo1_result == :ok and repo2_result == :ok do
          Logger.info("Database connectivity restored")
          :success
        else
          Logger.error("Database connectivity test failed: Prismatic.Repo: #{inspect(repo1_result)}, PrismaticWeb.Repo: #{inspect(repo2_result)}")
          :failure
        end
      rescue
        error ->
          Logger.error("Failed to heal database connectivity: #{inspect(error)}")
          :failure
      end
    end
  end

  defmodule PhoenixEndpoint do
    @moduledoc "Heals Phoenix endpoint issues by restarting or starting the endpoint and checking health."
    def heal(_issue) do
      Logger.info("Healing Phoenix endpoint issue")

      try do
        # Check if endpoint is already running
        endpoint_pid = Process.whereis(PrismaticWeb.Endpoint)
        Logger.debug("PrismaticWeb.Endpoint PID: #{inspect(endpoint_pid)}")
        case endpoint_pid do
          nil ->
            Logger.debug("Endpoint not running, attempting to start")
            # Try to start the endpoint
            case PrismaticWeb.Endpoint.start_link() do
              {:ok, pid} ->
                Logger.info("Phoenix endpoint started successfully, PID: #{inspect(pid)}")
                :success

              {:error, {:already_started, pid}} ->
                Logger.info("Phoenix endpoint already running, PID: #{inspect(pid)}")
                :success

              {:error, reason} ->
                Logger.error("Failed to start Phoenix endpoint: #{inspect(reason)}")
                :failure
            end

          pid when is_pid(pid) ->
            Logger.debug("Endpoint is running, checking health")
            # Endpoint is running, check if it's responsive
            health = PrismaticWeb.SelfHealing.AutoHealer.check_endpoint_health()
            Logger.debug("Endpoint health check result: #{inspect(health)}")
            case health do
              :ok ->
                Logger.info("Phoenix endpoint is healthy")
                :success

              :error ->
                Logger.warning("Phoenix endpoint unresponsive, restarting...")
                restart_result = PrismaticWeb.SelfHealing.AutoHealer.restart_endpoint()
                Logger.debug("Result of restart_endpoint: #{inspect(restart_result)}")
                restart_result
            end
        end
      rescue
        error ->
          Logger.error("Failed to heal Phoenix endpoint: #{inspect(error)}")
          :failure
      end
    end
  end

  defmodule MigrationConflicts do
    @moduledoc "Heals migration conflicts by removing duplicate migration files."
    def heal(%{conflicts: conflicts}) do
      Logger.info("Healing migration conflicts: #{inspect(conflicts)}")

      try do
        # For each conflict, remove the duplicate from Prismatic repo (keep PrismaticWeb version)
        conflicts
        |> Enum.each(fn table_name ->
          PrismaticWeb.SelfHealing.AutoHealer.remove_duplicate_migration(table_name)
        end)

        Logger.info("Migration conflicts resolved")
        :success
      rescue
        error ->
          Logger.error("Failed to heal migration conflicts: #{inspect(error)}")
          :failure
      end
    end

    def heal(_issue) do
      Logger.info("Healing general migration conflicts")

      try do
        # Remove known duplicate migrations
        duplicate_files = [
          "apps/prismatic/priv/repo/migrations/20251005232200_create_societies_tables.exs",
          "apps/prismatic_web/priv/repo/migrations/20251006004630_create_investigations_table.exs"
        ]

        duplicate_files
        |> Enum.each(fn file ->
          if File.exists?(file) do
            File.rm!(file)
            Logger.info("Removed duplicate migration: #{file}")
          end
        end)

        :success
      rescue
        error ->
          Logger.error("Failed to heal migration conflicts: #{inspect(error)}")
          :failure
      end
    end
  end

  defmodule DuplicateProcesses do
    @moduledoc "Heals duplicate Phoenix server processes by killing all but the most recent."
    def heal(%{count: count}) do
      Logger.info("Healing duplicate processes issue (#{count} processes)")

      try do
        # Kill all Phoenix server processes except the most recent one
        {output, 0} = System.cmd("ps", ["aux"])

        phoenix_pids =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "mix phx.server"))
          |> Enum.map(fn line ->
            line
            |> String.split()
            |> Enum.at(1)  # PID is second column
          end)
          |> Enum.filter(& &1 != nil)

        # Keep the most recent process, kill the rest
        case phoenix_pids do
          [] ->
            Logger.info("No Phoenix processes found")
            :success

          [_single] ->
            Logger.info("Only one Phoenix process running")
            :success

          [_keep | kill_pids] ->
            kill_pids
            |> Enum.each(fn pid ->
              System.cmd("kill", ["-TERM", pid])
              Logger.info("Killed duplicate Phoenix process: #{pid}")
            end)

            :success
        end
      rescue
        error ->
          Logger.error("Failed to heal duplicate processes: #{inspect(error)}")
          :failure
      end
    end
  end

  defmodule CriticalProcesses do
    @moduledoc "Heals critical processes by restarting any that are down."
    def heal(%{processes: down_processes}) do
      Logger.info("Healing critical processes: #{inspect(down_processes)}")

      try do
        down_processes
        |> Enum.each(fn process ->
          PrismaticWeb.SelfHealing.AutoHealer.restart_critical_process(process)
        end)

        :success
      rescue
        error ->
          Logger.error("Failed to heal critical processes: #{inspect(error)}")
          :failure
      end
    end
  end

  defmodule NetworkIssues do
    @moduledoc "Heals network/port issues by checking port 4000 and reporting conflicts."
    def heal(_issue) do
      Logger.info("Investigating network issues")

      try do
        # Check if another service is using port 4000
        case System.cmd("lsof", ["-i", ":4000"]) do
          {output, 0} when output != "" ->
            Logger.warning("Port 4000 is in use by another process: #{output}")
            :failure

          {_, _} ->
            Logger.info("Port 4000 appears to be available")
            :success
        end
      rescue
        error ->
          Logger.error("Failed to investigate network issues: #{inspect(error)}")
          :failure
      end
    end
  end

  ## Helper Functions

  defp check_endpoint_health do
    try do
      case :gen_tcp.connect('localhost', 4000, [], 5000) do
        {:ok, socket} ->
          :gen_tcp.close(socket)
          :ok

        {:error, _} ->
          :error
      end
    rescue
      _ -> :error
    end
  end

  defp restart_endpoint do
    try do
      # Stop endpoint if running
      case Process.whereis(PrismaticWeb.Endpoint) do
        nil -> :ok
        pid ->
          Process.exit(pid, :kill)
          :timer.sleep(1000)
      end

      # Start endpoint
      case PrismaticWeb.Endpoint.start_link() do
        {:ok, _pid} -> :success
        {:error, {:already_started, _pid}} -> :success
        {:error, _reason} -> :failure
      end
    rescue
      _ -> :failure
    end
  end

  defp remove_duplicate_migration(table_name) do
    # Look for migrations creating this table in Prismatic repo
    prismatic_path = "apps/prismatic/priv/repo/migrations"

    case File.ls(prismatic_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".exs"))
        |> Enum.each(fn file ->
          full_path = Path.join(prismatic_path, file)

          case File.read(full_path) do
            {:ok, content} ->
              if String.contains?(content, "create table(:#{table_name}") do
                File.rm!(full_path)
                Logger.info("Removed duplicate migration for table #{table_name}: #{file}")
              end

            {:error, _} -> :ok
          end
        end)

      {:error, _} -> :ok
    end
  end

  defp restart_critical_process(process) do
    Logger.info("Restarting critical process: #{process}")

    case process do
      PrismaticWeb.Endpoint ->
        restart_endpoint()

      PrismaticWeb.Metrics.Collector ->
        case PrismaticWeb.Metrics.Collector.start_link() do
          {:ok, _pid} -> Logger.info("Metrics collector restarted")
          {:error, {:already_started, _pid}} -> Logger.info("Metrics collector already running")
          {:error, reason} -> Logger.error("Failed to restart metrics collector: #{inspect(reason)}")
        end

      Prismatic.PubSub ->
        case Prismatic.PubSub.start_link() do
          {:ok, _pid} -> Logger.info("PubSub restarted")
          {:error, {:already_started, _pid}} -> Logger.info("PubSub already running")
          {:error, reason} -> Logger.error("Failed to restart PubSub: #{inspect(reason)}")
        end

      _ ->
        Logger.warning("Unknown critical process: #{process}")
    end
  end
end
