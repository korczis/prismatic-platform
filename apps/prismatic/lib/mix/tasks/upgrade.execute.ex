defmodule Mix.Tasks.Upgrade.Execute do
  @moduledoc """
  Execute a hot code upgrade plan.

  ## Usage

      # Execute from saved plan
      mix upgrade.execute --plan plan.json

      # Execute with custom options
      mix upgrade.execute --plan plan.json --health-check-interval 2000 --no-rollback

      # Force execution (skip confirmation)
      mix upgrade.execute --plan plan.json --force

  ## Options

    * `--plan` - Path to upgrade plan JSON file (required)
    * `--health-check-interval` - Interval between health checks in ms (default: 1000)
    * `--no-rollback` - Disable automatic rollback on failure
    * `--force` - Skip confirmation prompt
    * `--verbose` - Show detailed execution log

  ## Safety

  This command will:
  1. Run all pre-flight safety checks
  2. Create system checkpoints
  3. Load new code
  4. Perform hot-swap with health monitoring
  5. Run post-upgrade validation
  6. Automatically rollback on any failure (unless --no-rollback)

  """

  @shortdoc "Execute a hot code upgrade"

  use Mix.Task

  alias Prismatic.Upgrades.{Executor, Safety}

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _argv, _} =
      OptionParser.parse(args,
        strict: [
          plan: :string,
          health_check_interval: :integer,
          no_rollback: :boolean,
          force: :boolean,
          verbose: :boolean
        ]
      )

    plan_file = Map.get(opts, :plan)

    unless plan_file do
      Mix.shell().error("Error: --plan required")
      Mix.shell().info("Usage: mix upgrade.execute --plan PLAN_FILE")
      exit({:shutdown, 1})
    end

    unless File.exists?(plan_file) do
      Mix.shell().error("Error: Plan file '#{plan_file}' not found")
      exit({:shutdown, 1})
    end

    # Start application
    Mix.Task.run("app.start")

    # Load plan
    plan = load_plan(plan_file)

    # Display plan summary
    display_execution_summary(plan)

    # Confirm execution
    unless Map.get(opts, :force) do
      unless confirm_execution(plan) do
        Mix.shell().info("Execution cancelled")
        exit({:shutdown, 0})
      end
    end

    # Configure execution options
    exec_opts = [
      health_check_interval: Map.get(opts, :health_check_interval, 1000),
      rollback_on_error: !Map.get(opts, :no_rollback)
    ]

    # Run pre-flight safety checks
    Mix.shell().info("\n🔍 Running pre-flight safety checks...")

    gates = Safety.configure_gates()

    case Safety.pre_upgrade_check(gates) do
      {:ok, :pass} ->
        Mix.shell().info("✓ All safety checks passed")

      {:error, failures} ->
        Mix.shell().error("✗ Safety checks failed:")

        Enum.each(failures, fn failure ->
          Mix.shell().error(
            "  - #{failure.gate}: #{failure.actual} (threshold: #{failure.threshold})"
          )
        end)

        unless Map.get(opts, :force) do
          Mix.shell().error("\nAborting upgrade due to failed safety checks")
          Mix.shell().info("Use --force to override (not recommended)")
          exit({:shutdown, 1})
        else
          Mix.shell().info("\n⚠️  Proceeding anyway (--force enabled)")
        end
    end

    # Execute upgrade
    Mix.shell().info("\n🚀 Executing upgrade...")

    start_time = System.monotonic_time(:millisecond)

    case Executor.execute(plan, exec_opts) do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        display_success(result, end_time - start_time, opts)

        # Run post-upgrade checks
        run_post_upgrade_checks(gates, opts)

      {:error, reason} ->
        Mix.shell().error("\n✗ Upgrade failed: #{inspect(reason)}")

        if Map.get(exec_opts, :rollback_on_error) do
          Mix.shell().info("\n🔄 Automatic rollback initiated...")

          case Executor.perform_rollback(plan, reason) do
            {:ok, rollback_result} ->
              Mix.shell().info("✓ Rollback completed successfully")

              Mix.shell().info(
                "  Modules rolled back: #{inspect(rollback_result.modules_rolled_back)}"
              )

            {:error, rollback_error} ->
              Mix.shell().error("✗ Rollback failed: #{inspect(rollback_error)}")
              Mix.shell().error("⚠️  SYSTEM MAY BE IN INCONSISTENT STATE")
              Mix.shell().error("    Manual intervention required")
          end
        end

        exit({:shutdown, 1})
    end
  end

  defp load_plan(plan_file) do
    json = File.read!(plan_file)
    json_plan = Jason.decode!(json, keys: :atoms)

    # Reconstruct plan from JSON
    # Note: This is simplified, full implementation would need to:
    # 1. Convert module strings back to atoms
    # 2. Reconstruct functions for pre/post checks
    # 3. Rebuild rollback strategy
    #
    # For now, we'll create a minimal plan structure

    modules =
      Enum.map(json_plan.modules, fn mod ->
        %{
          module: String.to_existing_atom(mod.module),
          from_version: mod.from_version,
          to_version: mod.to_version,
          action: String.to_existing_atom(mod.action),
          risk: String.to_existing_atom(mod.risk),
          estimated_ms: mod.estimated_ms
        }
      end)

    upgrade_order = Enum.map(json_plan.upgrade_order, &String.to_existing_atom/1)

    %{
      modules: modules,
      upgrade_order: upgrade_order,
      dependencies: %{},
      risk_level: String.to_existing_atom(json_plan.risk_level),
      rollback_strategy: %{steps: [], restore_points: [], emergency_stop: false},
      pre_checks: [],
      post_checks: [],
      estimated_downtime_ms: json_plan.estimated_downtime_ms,
      metadata: json_plan.metadata || %{}
    }
  rescue
    Jason.DecodeError ->
      Mix.shell().error("Error: Invalid JSON in plan file")
      exit({:shutdown, 1})

    ArgumentError ->
      Mix.shell().error("Error: Plan file contains invalid module names")
      exit({:shutdown, 1})
  end

  defp display_execution_summary(plan) do
    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("UPGRADE EXECUTION PLAN")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("\n📊 Summary:")
    Mix.shell().info("  Modules to upgrade: #{length(plan.modules)}")
    Mix.shell().info("  Risk level: #{format_risk(plan.risk_level)}")
    Mix.shell().info("  Estimated downtime: #{plan.estimated_downtime_ms}ms")
    Mix.shell().info("\n📋 Modules:")

    plan.upgrade_order
    |> Enum.with_index(1)
    |> Enum.each(fn {module, index} ->
      step = Enum.find(plan.modules, &(&1.module == module))

      Mix.shell().info(
        "  #{index}. #{inspect(module)} (#{step.from_version} → #{step.to_version})"
      )
    end)
  end

  defp confirm_execution(plan) do
    Mix.shell().info("\n⚠️  This will perform a live hot code upgrade")
    Mix.shell().info("    Risk level: #{format_risk(plan.risk_level)}")

    if plan.risk_level in [:high, :critical] do
      Mix.shell().info("\n    ⚠️  HIGH RISK OPERATION")
      Mix.shell().info("    Consider backup and rollback procedures")
    end

    Mix.shell().prompt("\nProceed with upgrade? (yes/no)") |> String.trim() |> String.downcase() ==
      "yes"
  end

  defp display_success(result, duration_ms, opts) do
    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("✓ UPGRADE COMPLETED SUCCESSFULLY")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("\n📊 Results:")
    Mix.shell().info("  Duration: #{duration_ms}ms")
    Mix.shell().info("  Modules upgraded: #{length(result.modules_upgraded)}")
    Mix.shell().info("  Health status: #{format_health(result.health_status)}")

    if Map.get(opts, :verbose) do
      Mix.shell().info("\n📝 Details:")
      Mix.shell().info("  Modules:")

      Enum.each(result.modules_upgraded, fn module ->
        Mix.shell().info("    ✓ #{inspect(module)}")
      end)

      if result.telemetry do
        Mix.shell().info("\n  Telemetry:")
        Mix.shell().info("    Start: #{result.telemetry.start_time}")
        Mix.shell().info("    End: #{result.telemetry.end_time}")
        Mix.shell().info("    Duration: #{result.telemetry.duration_ms}ms")
      end
    end
  end

  defp run_post_upgrade_checks(gates, opts) do
    Mix.shell().info("\n🔍 Running post-upgrade health checks...")

    case Safety.post_upgrade_check(gates, stabilization_ms: 3000) do
      {:ok, :pass} ->
        Mix.shell().info("✓ All post-upgrade checks passed")
        Mix.shell().info("\n✅ Upgrade completed and verified successfully")

      {:error, failures} ->
        Mix.shell().error("✗ Post-upgrade checks failed:")

        Enum.each(failures, fn failure ->
          severity_icon =
            case failure.severity do
              :critical -> "🔴"
              :error -> "🟠"
              :warning -> "🟡"
            end

          Mix.shell().error(
            "  #{severity_icon} #{failure.gate}: #{failure.actual} (threshold: #{failure.threshold})"
          )
        end)

        if Map.get(opts, :verbose) do
          Mix.shell().info(
            "\n💡 Recommendation: Monitor system and consider rollback if issues persist"
          )
        end
    end
  end

  defp format_risk(:low), do: "🟢 LOW"
  defp format_risk(:medium), do: "🟡 MEDIUM"
  defp format_risk(:high), do: "🟠 HIGH"
  defp format_risk(:critical), do: "🔴 CRITICAL"

  defp format_health(:healthy), do: "🟢 HEALTHY"
  defp format_health(:degraded), do: "🟡 DEGRADED"
  defp format_health(:failed), do: "🔴 FAILED"
end
