defmodule Mix.Tasks.Evolution do
  @shortdoc "Autonomous Evolution Orchestrator CLI"

  @moduledoc """
  Autonomous Evolution Orchestrator CLI

  The ultimate tool for autonomous platform evolution, integrating all mycelial
  systems to enable self-improving platform capabilities.

  ## Usage

      # Run full platform evolution
      mix evolution run

      # Analyze evolution opportunities (dry run)
      mix evolution analyze

      # Evolve specific module
      mix evolution module MyModule --strategy performance

      # Show evolution status
      mix evolution status

      # Rollback last N evolutions
      mix evolution rollback --count 1

      # Create checkpoint
      mix evolution checkpoint --name "pre-refactor"

      # Restore from checkpoint
      mix evolution restore --id checkpoint_20260126_120000

  ## Options

      --strategy, -s    Evolution strategy (performance, patterns, architecture, dependencies, quality)
      --dry-run, -d     Analyze without applying changes
      --force, -f       Bypass quality gate checks
      --max-changes     Maximum changes to apply (default: 100)
      --verbose, -v     Verbose output
      --json            Output in JSON format

  ## Configuration

      config :prismatic_mycelial_nx, :evolution_orchestrator,
        strategies: [:performance, :patterns],
        safety_level: :strict,
        auto_rollback: true,
        quality_floor: 95
  """

  use Mix.Task

  alias PrismaticMycelialNx.Evolution.Orchestrator

  @strategies %{
    "performance" => :performance_optimization,
    "patterns" => :pattern_refactoring,
    "architecture" => :architecture_improvement,
    "dependencies" => :dependency_simplification,
    "quality" => :quality_restoration
  }

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, commands, _} =
      OptionParser.parse(args,
        aliases: [s: :strategy, d: :dry_run, f: :force, v: :verbose],
        switches: [
          strategy: :string,
          dry_run: :boolean,
          force: :boolean,
          max_changes: :integer,
          verbose: :boolean,
          json: :boolean,
          count: :integer,
          name: :string,
          id: :string
        ]
      )

    command = List.first(commands) || "status"

    case command do
      "run" -> run_evolution(opts)
      "analyze" -> analyze_opportunities(opts)
      "module" -> evolve_module(Enum.drop(commands, 1), opts)
      "status" -> show_status(opts)
      "rollback" -> rollback_evolutions(opts)
      "checkpoint" -> create_checkpoint(opts)
      "restore" -> restore_checkpoint(opts)
      "metrics" -> show_metrics(opts)
      "help" -> show_help()
      _ -> unknown_command(command)
    end
  end

  # ============================================================================
  # Commands
  # ============================================================================

  defp run_evolution(opts) do
    ensure_orchestrator_started()

    strategies = parse_strategies(opts)
    dry_run = Keyword.get(opts, :dry_run, false)
    force = Keyword.get(opts, :force, false)
    max_changes = Keyword.get(opts, :max_changes, 100)

    Mix.shell().info("Starting platform evolution...")

    if dry_run do
      Mix.shell().info("  Mode: Dry Run (no changes will be applied)")
    end

    if strategies != [] do
      Mix.shell().info("  Strategies: #{Enum.join(strategies, ", ")}")
    else
      Mix.shell().info("  Strategies: All")
    end

    evolution_opts = [
      strategies: if(strategies == [], do: nil, else: strategies),
      dry_run: dry_run,
      force: force,
      max_changes: max_changes
    ]
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)

    case Orchestrator.evolve_platform(evolution_opts) do
      {:ok, result} ->
        display_evolution_result(result, opts)

      {:error, reason} ->
        Mix.shell().error("Evolution failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp analyze_opportunities(opts) do
    ensure_orchestrator_started()

    Mix.shell().info("Analyzing evolution opportunities...")

    case Orchestrator.analyze_evolution_opportunities(depth: :deep) do
      {:ok, analysis} ->
        display_analysis(analysis, opts)

      {:error, reason} ->
        Mix.shell().error("Analysis failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp evolve_module(args, opts) do
    ensure_orchestrator_started()

    case args do
      [module_name | _] ->
        module = Module.concat([module_name])
        strategy = parse_strategy(Keyword.get(opts, :strategy, "performance"))

        Mix.shell().info("Evolving module: #{inspect(module)}")
        Mix.shell().info("  Strategy: #{strategy}")

        case Orchestrator.evolve_module(module, strategy: strategy) do
          {:ok, result} ->
            display_evolution_result(result, opts)

          {:error, reason} ->
            Mix.shell().error("Module evolution failed: #{inspect(reason)}")
            exit({:shutdown, 1})
        end

      [] ->
        Mix.shell().error("Usage: mix evolution module MyModule [--strategy performance]")
        exit({:shutdown, 1})
    end
  end

  defp show_status(opts) do
    ensure_orchestrator_started()

    status = Orchestrator.status()

    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(status, pretty: true))
    else
      display_status(status)
    end
  end

  defp rollback_evolutions(opts) do
    ensure_orchestrator_started()

    count = Keyword.get(opts, :count, 1)

    Mix.shell().info("Rolling back #{count} evolution(s)...")

    case Orchestrator.rollback(count) do
      {:ok, result} ->
        Mix.shell().info("Rollback successful:")
        Mix.shell().info("  Status: #{result.status}")
        Mix.shell().info("  Rolled back: #{result.rolled_back}")
        Mix.shell().info("  Remaining: #{result.remaining}")

      {:error, reason} ->
        Mix.shell().error("Rollback failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp create_checkpoint(opts) do
    ensure_orchestrator_started()

    name = Keyword.get(opts, :name)

    Mix.shell().info("Creating checkpoint#{if name, do: ": #{name}", else: ""}...")

    case Orchestrator.checkpoint(name) do
      {:ok, checkpoint_id} ->
        Mix.shell().info("Checkpoint created: #{checkpoint_id}")

      {:error, reason} ->
        Mix.shell().error("Checkpoint creation failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp restore_checkpoint(opts) do
    ensure_orchestrator_started()

    case Keyword.get(opts, :id) do
      nil ->
        Mix.shell().error("Usage: mix evolution restore --id CHECKPOINT_ID")
        exit({:shutdown, 1})

      checkpoint_id ->
        Mix.shell().info("Restoring from checkpoint: #{checkpoint_id}...")

        case Orchestrator.restore(checkpoint_id) do
          :ok ->
            Mix.shell().info("Restore successful")

          {:error, reason} ->
            Mix.shell().error("Restore failed: #{inspect(reason)}")
            exit({:shutdown, 1})
        end
    end
  end

  defp show_metrics(opts) do
    ensure_orchestrator_started()

    status = Orchestrator.status()
    metrics = status.metrics

    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(metrics, pretty: true))
    else
      Mix.shell().info("""

      ============================================================
      EVOLUTION METRICS
      ============================================================

        Total Evolutions: #{metrics.total || 0}
        Success Rate: #{metrics.success_rate || 0}%
        Failure Rate: #{metrics.failure_rate || 0}%

        Average Duration: #{metrics.avg_duration_ms || 0}ms
        P50 Duration: #{metrics.p50_duration_ms || 0}ms
        P99 Duration: #{metrics.p99_duration_ms || 0}ms

        Changes per Evolution: #{metrics.changes_per_evolution || 0}
        Uptime: #{metrics.uptime_seconds || 0}s
      """)
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp unknown_command(command) do
    Mix.shell().error("Unknown command: #{command}")
    Mix.shell().info("\nAvailable commands: run, analyze, module, status, rollback, checkpoint, restore, metrics, help")
    exit({:shutdown, 1})
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp ensure_orchestrator_started do
    case Orchestrator.start_link(name: Orchestrator) do
      {:ok, _pid} ->
        :ok

      {:error, {:already_started, _pid}} ->
        :ok

      {:error, reason} ->
        Mix.shell().error("Failed to start orchestrator: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp parse_strategies(opts) do
    case Keyword.get(opts, :strategy) do
      nil -> []
      strategy_str -> [parse_strategy(strategy_str)]
    end
  end

  defp parse_strategy(strategy_str) do
    case Map.get(@strategies, strategy_str) do
      nil ->
        Mix.shell().error("Unknown strategy: #{strategy_str}")
        Mix.shell().info("Available: #{Enum.join(Map.keys(@strategies), ", ")}")
        exit({:shutdown, 1})

      strategy ->
        strategy
    end
  end

  defp display_evolution_result(result, opts) do
    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(result, pretty: true))
    else
      Mix.shell().info("""

      ============================================================
      EVOLUTION RESULT
      ============================================================

        Status: #{result.status}
        Duration: #{result.duration_ms || 0}ms
        Changes Applied: #{result.metrics[:applied] || length(result.changes || [])}
        #{if result.metrics[:failed], do: "Changes Failed: #{result.metrics.failed}", else: ""}
        Rollback Available: #{result.rollback_available}
      """)

      if Keyword.get(opts, :verbose) and result.changes != [] do
        Mix.shell().info("\n  Changes:")

        Enum.each(result.changes, fn change ->
          Mix.shell().info("    - [#{change.priority}] #{change.description}")
        end)
      end
    end
  end

  defp display_analysis(analysis, opts) do
    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(analysis, pretty: true))
    else
      Mix.shell().info("""

      ============================================================
      EVOLUTION OPPORTUNITIES ANALYSIS
      ============================================================

        Urgent Issues: #{analysis.urgent_issues || 0}
        Quick Wins: #{length(analysis.quick_wins || [])}
        Performance Opportunities: #{length(analysis.performance_opportunities || [])}
        Pattern Opportunities: #{length(analysis.pattern_opportunities || [])}
        Architecture Opportunities: #{length(analysis.architecture_opportunities || [])}
        Total Recommendations: #{length(analysis.recommendations || [])}

        Analyzed at: #{analysis.timestamp}
      """)

      if Keyword.get(opts, :verbose) and analysis.recommendations != [] do
        Mix.shell().info("\n  Top Recommendations:")

        analysis.recommendations
        |> Enum.take(10)
        |> Enum.each(fn rec ->
          Mix.shell().info("    - [#{rec.priority}] #{rec.description}")
        end)
      end
    end
  end

  defp display_status(status) do
    health_emoji =
      case status.health do
        :healthy -> "[OK]"
        :degraded -> "[WARN]"
        :unhealthy -> "[ERROR]"
        :overloaded -> "[CRIT]"
      end

    Mix.shell().info("""

    ============================================================
    EVOLUTION ORCHESTRATOR STATUS
    ============================================================

      Health: #{health_emoji} #{status.health}
      Active Evolutions: #{status.active_evolutions}
      History Count: #{status.history_count}
      Rollback Depth: #{status.rollback_depth}
      Uptime: #{status.uptime_seconds}s

      Subsystems:
        Dependency Graph: #{if status.subsystems.dependency_graph, do: "[OK]", else: "[OFF]"}
        Cache: #{if status.subsystems.cache, do: "[OK]", else: "[OFF]"}
        Sync: #{if status.subsystems.sync, do: "[OK]", else: "[OFF]"}

      Configuration:
        Safety Level: #{status.config.safety_level}
        Quality Floor: #{status.config.quality_floor}
        Parallel Evolutions: #{status.config.parallel_evolutions}
    """)
  end
end
