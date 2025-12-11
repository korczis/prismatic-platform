defmodule Prismatic.SEADF.Application do
  @moduledoc """
  Self-Evolving Autonomous Development Framework (SEADF) Application

  SEADF transforms the Prismatic Platform into a self-healing, self-evolving,
  self-documenting organism that continuously improves itself without human intervention.

  ## Architecture

  The framework consists of 6 core subsystems (implemented):

  1. **Scanner** - Continuous opportunity detection using ML-based prioritization
  2. **Pipeline** - Self-executing enhancement pipeline with CASCADE integration
  3. **QualityGuardian** - Maintains 100/100 quality score through auto-fixing
  4. **KnowledgeSync** - Real-time documentation and pattern learning
  5. **CrossDomainInnovator** - Mycelial intelligence for cross-domain improvements
  6. **AutonomousReporter** - Autonomous progress reporting and communication

  ## Future Subsystems (planned):

  7. **MycelialEvolution** - Genetic evolution cycles with MENDEL integration
  8. **HealthMonitor** - System health monitoring and diagnostics
  9. **SafetyCoordinator** - Safety mechanism coordination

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

  @impl true
  def start(_type, _args) do
    Logger.info("[SEADF] Starting Self-Evolving Autonomous Development Framework")

    # Load configuration
    config = load_seadf_config()

    # Validate prerequisites
    case validate_prerequisites() do
      :ok -> start_framework(config)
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
      {Prismatic.SEADF.CrossDomainInnovator, config}

      # TODO: Future subsystems (not yet implemented)
      # {Prismatic.SEADF.MycelialEvolution, config},
      # {Prismatic.SEADF.HealthMonitor, config},
      # {Prismatic.SEADF.SafetyCoordinator, config}
    ]

    opts = [strategy: :one_for_one, name: Prismatic.SEADF.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[SEADF] Framework started successfully - Endless autonomous development active")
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
      _ -> {:error, "Mycelial network module not available"}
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

    missing = Enum.filter(required_modules, fn mod ->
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
end