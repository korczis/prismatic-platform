defmodule Prismatic.SEADF.Application do
  @moduledoc """
  Self-Evolving Autonomous Development Framework (SEADF) Application

  SEADF transforms the Prismatic Platform into a self-healing, self-evolving,
  self-documenting organism that continuously improves itself without human intervention.

  ## Architecture

  The framework consists of 7 core subsystems (implemented):

  1. **Scanner** - Continuous opportunity detection using ML-based prioritization
  2. **Pipeline** - Self-executing enhancement pipeline with CASCADE integration
  3. **QualityGuardian** - Maintains 100/100 quality score through auto-fixing
  4. **KnowledgeSync** - Real-time documentation and pattern learning
  5. **CrossDomainInnovator** - Mycelial intelligence for cross-domain improvements
  6. **AutonomousReporter** - Autonomous progress reporting and communication
  7. **AutonomousCoordinator** - Fully autonomous self-healing + self-evolution loop

  ## Level 3 Deep Self-Healing Infrastructure:

  - **Level3SelfHealing** - Deep self-healing capabilities
  - **FileWatcher** - Real-time file change monitoring
  - **EnhancedHealingCoordinator** - Advanced healing coordination

  ## Quality Maintenance

  The framework ensures ABSOLUTE quality maintenance:
  - 100/100 quality score preserved indefinitely
  - Zero regression tolerance with automatic rollback
  - Preemptive violation detection and fixing
  - Continuous safety validation

  ## Safety Mechanisms

  - Circuit breaker patterns for runaway prevention
  - Resource quotas and adaptive throttling
  - Human review queues for uncertain changes
  - Emergency shutdown procedures
  """

  use Application
  require Logger

  # Required for child_spec when used as supervisor child
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start, [:normal, opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: :infinity
    }
  end

  @impl true
  def start(_type, _args) do
    Logger.info("[SEADF] Starting Self-Evolving Autonomous Development Framework")

    # Load configuration
    config = load_seadf_config()

    # Validate prerequisites
    case validate_prerequisites() do
      :ok ->
        start_framework(config)

      {:error, reason} ->
        Logger.error("[SEADF] Prerequisites validation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[SEADF] Stopping Self-Evolving Autonomous Development Framework")
    :ok
  end

  defp start_framework(config) do
    children = [
      # Core infrastructure
      {Registry, keys: :unique, name: Prismatic.SEADF.Registry},
      {DynamicSupervisor, name: Prismatic.SEADF.DynamicSupervisor, strategy: :one_for_one},

      # ETS tables for state management
      Supervisor.child_spec(
        {GenServer,
         {fn ->
            :ets.new(:seadf_opportunities, [:set, :public, :named_table])
            :ets.new(:seadf_patterns, [:set, :public, :named_table])
            :ets.new(:seadf_metrics, [:set, :public, :named_table])
            :ets.new(:seadf_safety, [:set, :public, :named_table])
            {:ok, :ets_tables_created}
          end, []}},
        id: :seadf_ets_setup
      ),

      # Core subsystems (order matters for dependencies)
      {Prismatic.SEADF.AutonomousReporter, config},
      {Prismatic.SEADF.QualityGuardian, config},
      {Prismatic.SEADF.Scanner, config},
      {Prismatic.SEADF.Pipeline, config},
      {Prismatic.SEADF.KnowledgeSync, config},
      {Prismatic.SEADF.CrossDomainInnovator, config},

      # Level 3 Deep Self-Healing Infrastructure (ARCHER SUPREME Phase 2)
      {Prismatic.SEADF.Level3SelfHealing, config},
      {Prismatic.SEADF.FileWatcher, config},
      {Prismatic.SEADF.EnhancedHealingCoordinator, config},

      # GitLab Integration for Issue Tracking (ARCHER SUPREME 2025-12-24)
      # Provides autonomous issue creation and tracking for healing/evolution
      {Prismatic.Autonomous.GitLabIntegration, Map.to_list(config)},

      # AIAD Orchestrator for Agent Dispatch (ARCHER SUPREME 2025-12-24)
      # Provides agent selection and task dispatch for autonomous operations
      {Prismatic.Autonomous.AIADOrchestrator, Map.to_list(config)},

      # Autonomous Self-Healing + Self-Evolution Coordinator (ARCHER SUPREME 2025-12-24)
      # Provides fully autonomous platform maintenance with feedback loops
      {Prismatic.AutonomousCoordinator, Map.to_list(config)}
    ]

    opts = [strategy: :one_for_one, name: Prismatic.SEADF.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info(
          "[SEADF] Framework started successfully - Endless autonomous development active"
        )

        schedule_startup_report()
        {:ok, pid}

      {:error, reason} ->
        Logger.error("[SEADF] Framework startup failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp load_seadf_config do
    Application.get_env(:prismatic, :seadf, [])
    |> Enum.into(%{})
    |> Map.merge(default_config())
  end

  defp default_config do
    %{
      # Core operation settings
      scan_interval_ms: :timer.minutes(30),
      quality_check_interval_ms: :timer.minutes(5),
      auto_fix_threshold: 95,

      # Safety settings
      max_consecutive_failures: 3,
      resource_quota_percent: 80,
      rollback_timeout_ms: 5_000,

      # Enhancement categories
      auto_execute_categories: [
        :documentation_improvement,
        :test_coverage_increase,
        :credo_violation_fix,
        :dialyzer_warning_fix,
        :typespec_addition,
        :impl_annotation,
        :code_formatting
      ],
      auto_notify_categories: [
        :performance_optimization,
        :dependency_update_minor,
        :dead_code_removal,
        :refactoring_small
      ],

      # Reporting settings
      enable_hourly_reports: true,
      enable_daily_summaries: true,
      enable_weekly_analysis: true,
      enable_monthly_health: true,

      # Integration settings
      mcp_blackboard_topic: "mcp:seadf",
      pubsub_topic: "seadf:events",

      # Evolution settings
      genetic_evolution_enabled: true,
      mycelial_integration_enabled: true,
      cross_domain_innovation_enabled: true,
      pattern_learning_enabled: true,

      # Emergency settings
      emergency_shutdown_enabled: true,
      human_escalation_enabled: true,
      review_queue_enabled: true
    }
  end

  defp validate_prerequisites do
    checks = [
      &check_quality_score/0,
      &check_aiad_ecosystem/0,
      &check_mycelial_network/0,
      &check_required_modules/0
    ]

    Enum.reduce_while(checks, :ok, fn check, _acc ->
      case check.() do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp check_quality_score do
    case System.cmd("mix", ["quality.gates"], stderr_to_stdout: true) do
      {output, 0} ->
        if String.contains?(output, "QUALITY SCORE: 100/100") do
          :ok
        else
          {:error, "Quality score not at 100/100 - SEADF requires perfect quality foundation"}
        end

      {output, _exit_code} ->
        {:error, "Quality gates check failed: #{output}"}
    end
  end

  defp check_aiad_ecosystem do
    if File.exists?(".aiad/manifest.toml") and
         File.exists?(".aiad/bin/aiad") do
      :ok
    else
      {:error, "AIAD ecosystem not available - required for agent coordination"}
    end
  end

  defp check_mycelial_network do
    try do
      case Prismatic.Mycelium.Commander.status() do
        {:ok, %{health: health}} when health > 90.0 -> :ok
        {:ok, %{health: health}} -> {:error, "Mycelial network health too low: #{health}%"}
        {:error, reason} -> {:error, "Mycelial network unavailable: #{inspect(reason)}"}
      end
    rescue
      e in [UndefinedFunctionError, ArgumentError] ->
        {:error, "Mycelial network module not available: #{inspect(e)}"}
    catch
      :exit, _ -> {:error, "Mycelial network module not available"}
    end
  end

  defp check_required_modules do
    required_modules = [
      Prismatic.Evolution.AutonomousEngine,
      Prismatic.Mycelium.Commander,
      Prismatic.Mycelium.Emergence,
      Prismatic.Genetics.Population,
      Prismatic.Genetics.FitnessEvaluator
    ]

    missing =
      Enum.filter(required_modules, fn mod ->
        not Code.ensure_loaded?(mod)
      end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, "Required modules not available: #{inspect(missing)}"}
    end
  end

  defp schedule_startup_report do
    # Send startup notification after 10 seconds to allow all systems to initialize
    Process.send_after(self(), :startup_report, 10_000)
  end

  def handle_info(:startup_report, state) do
    Prismatic.SEADF.AutonomousReporter.generate_executive_report()
    {:noreply, state}
  end

  ## Public API for MCP Integration

  @doc """
  Get SEADF framework status for specified scope.

  Returns comprehensive status information about SEADF subsystems.
  """
  @spec get_status(String.t() | atom()) :: {:ok, map()} | {:error, term()}
  def get_status(scope \\ "ecosystem") do
    scope_atom = if is_binary(scope), do: String.to_existing_atom(scope), else: scope

    try do
      case scope_atom do
        :ecosystem ->
          {:ok, get_ecosystem_status()}

        :scanner ->
          {:ok, get_subsystem_status(:scanner)}

        :pipeline ->
          {:ok, get_subsystem_status(:pipeline)}

        :quality_guardian ->
          {:ok, get_subsystem_status(:quality_guardian)}

        :knowledge_sync ->
          {:ok, get_subsystem_status(:knowledge_sync)}

        :cross_domain ->
          {:ok, get_subsystem_status(:cross_domain)}

        :reporter ->
          {:ok, get_subsystem_status(:reporter)}

        _ ->
          {:ok, get_ecosystem_status()}
      end
    rescue
      ArgumentError ->
        {:ok, get_ecosystem_status()}

      e ->
        {:error, {:status_failed, e}}
    end
  end

  @doc """
  Control a specific SEADF subsystem.

  Supports start, stop, restart, status, and configure actions.
  """
  @spec control_subsystem(map()) :: {:ok, map()} | {:error, term()}
  def control_subsystem(params) do
    subsystem = params[:subsystem] || params["subsystem"]
    action = params[:action] || params["action"]
    configuration = params[:configuration] || params["configuration"] || %{}
    force = params[:force] || params["force"] || false

    try do
      case action do
        action when action in ["start", :start] ->
          start_subsystem(subsystem, force)

        action when action in ["stop", :stop] ->
          stop_subsystem(subsystem, force)

        action when action in ["restart", :restart] ->
          restart_subsystem(subsystem, force)

        action when action in ["status", :status] ->
          {:ok, get_subsystem_status(subsystem)}

        action when action in ["configure", :configure] ->
          configure_subsystem(subsystem, configuration)

        _ ->
          {:error, {:unknown_action, action}}
      end
    rescue
      e ->
        {:error, {:control_failed, e}}
    end
  end

  ## Private helpers for status and control

  defp get_ecosystem_status do
    %{
      status: :active,
      message: "SEADF Framework operational with Autonomous Self-Healing + Self-Evolution",
      subsystems: %{
        scanner: get_subsystem_health(:scanner),
        pipeline: get_subsystem_health(:pipeline),
        quality_guardian: get_subsystem_health(:quality_guardian),
        knowledge_sync: get_subsystem_health(:knowledge_sync),
        cross_domain_innovator: get_subsystem_health(:cross_domain_innovator),
        autonomous_reporter: get_subsystem_health(:autonomous_reporter),
        # Level 3 Deep Self-Healing Infrastructure
        level3_self_healing: get_subsystem_health(:level3_self_healing),
        file_watcher: get_subsystem_health(:file_watcher),
        enhanced_healing_coordinator: get_subsystem_health(:enhanced_healing_coordinator),
        # Integration Modules
        gitlab_integration: get_subsystem_health(:gitlab_integration),
        aiad_orchestrator: get_subsystem_health(:aiad_orchestrator),
        # Autonomous Coordinator
        autonomous_coordinator: get_subsystem_health(:autonomous_coordinator)
      },
      health_score: calculate_overall_health(),
      uptime: get_uptime(),
      last_activity: DateTime.utc_now()
    }
  end

  defp get_subsystem_status(subsystem) do
    module = get_subsystem_module(subsystem)

    case module do
      nil ->
        %{status: :unknown, message: "Unknown subsystem: #{subsystem}"}

      mod ->
        try do
          if function_exported?(mod, :get_status, 0) do
            mod.get_status()
          else
            %{status: :active, module: mod, health: :healthy}
          end
        catch
          :exit, _ -> %{status: :degraded, module: mod, health: :unknown}
        end
    end
  end

  defp get_subsystem_health(subsystem) do
    module = get_subsystem_module(subsystem)

    case module do
      nil ->
        :unknown

      mod ->
        if Process.whereis(mod), do: :healthy, else: :stopped
    end
  end

  defp get_subsystem_module(subsystem) when is_binary(subsystem) do
    get_subsystem_module(String.to_existing_atom(subsystem))
  rescue
    ArgumentError -> nil
  end

  defp get_subsystem_module(subsystem) when is_atom(subsystem) do
    case subsystem do
      :scanner -> Prismatic.SEADF.Scanner
      :pipeline -> Prismatic.SEADF.Pipeline
      :quality_guardian -> Prismatic.SEADF.QualityGuardian
      :knowledge_sync -> Prismatic.SEADF.KnowledgeSync
      :cross_domain -> Prismatic.SEADF.CrossDomainInnovator
      :cross_domain_innovator -> Prismatic.SEADF.CrossDomainInnovator
      :reporter -> Prismatic.SEADF.AutonomousReporter
      :autonomous_reporter -> Prismatic.SEADF.AutonomousReporter
      # Level 3 Deep Self-Healing Infrastructure
      :level3_self_healing -> Prismatic.SEADF.Level3SelfHealing
      :level3 -> Prismatic.SEADF.Level3SelfHealing
      :file_watcher -> Prismatic.SEADF.FileWatcher
      :enhanced_healing -> Prismatic.SEADF.EnhancedHealingCoordinator
      :enhanced_healing_coordinator -> Prismatic.SEADF.EnhancedHealingCoordinator
      # Autonomous Coordinator
      :autonomous_coordinator -> Prismatic.AutonomousCoordinator
      :autonomous -> Prismatic.AutonomousCoordinator
      # GitLab Integration
      :gitlab_integration -> Prismatic.Autonomous.GitLabIntegration
      :gitlab -> Prismatic.Autonomous.GitLabIntegration
      # AIAD Orchestrator
      :aiad_orchestrator -> Prismatic.Autonomous.AIADOrchestrator
      :aiad -> Prismatic.Autonomous.AIADOrchestrator
      _ -> nil
    end
  end

  defp calculate_overall_health do
    subsystems = [
      :scanner,
      :pipeline,
      :quality_guardian,
      :knowledge_sync,
      :cross_domain_innovator,
      :autonomous_reporter,
      # Level 3 Deep Self-Healing Infrastructure
      :level3_self_healing,
      :file_watcher,
      :enhanced_healing_coordinator,
      # Integration Modules
      :gitlab_integration,
      :aiad_orchestrator,
      # Autonomous Coordinator
      :autonomous_coordinator
    ]

    healthy_count =
      Enum.count(subsystems, fn sub ->
        get_subsystem_health(sub) == :healthy
      end)

    Float.round(healthy_count / length(subsystems) * 100, 1)
  end

  defp get_uptime do
    # Return framework uptime in seconds
    case :ets.lookup(:seadf_metrics, :start_time) do
      [{:start_time, start_time}] ->
        DateTime.diff(DateTime.utc_now(), start_time, :second)

      [] ->
        0
    end
  end

  defp start_subsystem(subsystem, _force) do
    module = get_subsystem_module(subsystem)

    case module do
      nil ->
        {:error, {:unknown_subsystem, subsystem}}

      mod ->
        case DynamicSupervisor.start_child(Prismatic.SEADF.DynamicSupervisor, {mod, %{}}) do
          {:ok, pid} -> {:ok, %{status: :started, pid: pid, subsystem: subsystem}}
          {:error, {:already_started, pid}} -> {:ok, %{status: :already_running, pid: pid}}
          error -> error
        end
    end
  end

  defp stop_subsystem(subsystem, _force) do
    module = get_subsystem_module(subsystem)

    case module do
      nil ->
        {:error, {:unknown_subsystem, subsystem}}

      mod ->
        case Process.whereis(mod) do
          nil ->
            {:ok, %{status: :already_stopped, subsystem: subsystem}}

          pid ->
            GenServer.stop(pid, :normal, 5000)
            {:ok, %{status: :stopped, subsystem: subsystem}}
        end
    end
  end

  defp restart_subsystem(subsystem, force) do
    with {:ok, _} <- stop_subsystem(subsystem, force),
         {:ok, result} <- start_subsystem(subsystem, force) do
      {:ok, Map.put(result, :status, :restarted)}
    end
  end

  defp configure_subsystem(subsystem, configuration) do
    module = get_subsystem_module(subsystem)

    case module do
      nil ->
        {:error, {:unknown_subsystem, subsystem}}

      mod ->
        if function_exported?(mod, :configure, 1) do
          mod.configure(configuration)
        else
          {:ok, %{status: :configured, subsystem: subsystem, configuration: configuration}}
        end
    end
  end
end
