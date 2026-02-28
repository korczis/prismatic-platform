defmodule Mix.Tasks.Upgrade.Rollback do
  @moduledoc """
  Rollback a failed or problematic upgrade.

  ## Usage

      # Rollback using saved plan
      mix upgrade.rollback --plan plan.json

      # Rollback specific modules
      mix upgrade.rollback --modules "Prismatic.MCP.Exec.Server,Prismatic.Agents.Memory"

      # Force rollback without confirmation
      mix upgrade.rollback --plan plan.json --force

      # Show what would be rolled back (dry-run)
      mix upgrade.rollback --plan plan.json --dry-run

  ## Options

    * `--plan` - Path to original upgrade plan JSON file
    * `--modules` - Comma-separated list of modules to rollback
    * `--force` - Skip confirmation prompt
    * `--dry-run` - Show rollback plan without executing
    * `--reason` - Reason for rollback (for logging)

  ## Safety

  Rollback will:
  1. Verify rollback is possible
  2. Create backup of current state
  3. Load previous module versions
  4. Trigger code_change/3 with previous version
  5. Verify system health after rollback

  """

  @shortdoc "Rollback a failed upgrade"

  use Mix.Task

  alias Prismatic.Upgrades.{Executor, Safety}

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _argv, _} =
      OptionParser.parse(args,
        strict: [
          plan: :string,
          modules: :string,
          force: :boolean,
          dry_run: :boolean,
          reason: :string
        ]
      )

    # Start application
    Mix.Task.run("app.start")

    plan =
      cond do
        Map.get(opts, :plan) ->
          load_plan(Map.get(opts, :plan))

        Map.get(opts, :modules) ->
          create_rollback_plan_from_modules(Map.get(opts, :modules))

        true ->
          Mix.shell().error("Error: --plan or --modules required")
          Mix.shell().info("Usage: mix upgrade.rollback --plan PLAN_FILE")
          Mix.shell().info("   or: mix upgrade.rollback --modules \"Module1,Module2\"")
          exit({:shutdown, 1})
      end

    # Display rollback plan
    display_rollback_plan(plan, opts)

    if Map.get(opts, :dry_run) do
      Mix.shell().info("\n✓ Dry-run complete (no changes made)")
      exit({:shutdown, 0})
    end

    # Confirm rollback
    unless Map.get(opts, :force) do
      unless confirm_rollback(plan) do
        Mix.shell().info("Rollback cancelled")
        exit({:shutdown, 0})
      end
    end

    # Pre-rollback health check
    Mix.shell().info("\n🔍 Checking system health before rollback...")

    case Safety.assess_health() do
      :critical ->
        Mix.shell().error("⚠️  System health is CRITICAL")
        Mix.shell().info("    Proceeding with rollback may be risky")

        unless Map.get(opts, :force) do
          unless Mix.shell().prompt("\nProceed anyway? (yes/no)")
                 |> String.trim()
                 |> String.downcase() == "yes" do
            exit({:shutdown, 1})
          end
        end

      status ->
        Mix.shell().info("  Current health: #{format_health_status(status)}")
    end

    # Execute rollback
    reason = Map.get(opts, :reason) || "manual rollback"
    Mix.shell().info("\n🔄 Executing rollback...")
    Mix.shell().info("  Reason: #{reason}")

    start_time = System.monotonic_time(:millisecond)

    case Executor.perform_rollback(plan, reason) do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        display_success(result, end_time - start_time)

        # Post-rollback health check
        run_post_rollback_checks()

      {:error, error} ->
        Mix.shell().error("\n✗ Rollback failed: #{inspect(error)}")
        Mix.shell().error("⚠️  SYSTEM MAY BE IN INCONSISTENT STATE")
        Mix.shell().error("    Manual intervention required")
        exit({:shutdown, 1})
    end
  end

  defp load_plan(plan_file) do
    unless File.exists?(plan_file) do
      Mix.shell().error("Error: Plan file '#{plan_file}' not found")
      exit({:shutdown, 1})
    end

    json = File.read!(plan_file)
    json_plan = Jason.decode!(json, keys: :atoms)

    # Reconstruct rollback plan
    modules =
      Enum.map(json_plan.modules, fn mod ->
        %{
          module: String.to_existing_atom(mod.module),
          from_version: mod.to_version,
          to_version: mod.from_version,
          action: :rollback
        }
      end)

    %{
      modules: modules,
      rollback_strategy: %{
        steps:
          Enum.map(modules, fn mod ->
            %{
              module: mod.module,
              to_version: mod.to_version,
              action: :restore
            }
          end),
        restore_points: [],
        emergency_stop: true
      }
    }
  rescue
    Jason.DecodeError ->
      Mix.shell().error("Error: Invalid JSON in plan file")
      exit({:shutdown, 1})
  end

  defp create_rollback_plan_from_modules(modules_str) do
    modules =
      modules_str
      |> String.split(",")
      |> Enum.map(fn name ->
        module = Module.concat([String.trim(name)])

        unless Code.ensure_loaded?(module) do
          Mix.shell().error("Error: Module #{name} not found")
          exit({:shutdown, 1})
        end

        case get_module_version(module) do
          {:ok, current_version} ->
            %{
              module: module,
              from_version: current_version,
              to_version: "1.0.0",
              action: :rollback
            }

          _ ->
            Mix.shell().error("Error: Cannot determine version for #{name}")
            exit({:shutdown, 1})
        end
      end)

    %{
      modules: modules,
      rollback_strategy: %{
        steps:
          Enum.map(modules, fn mod ->
            %{
              module: mod.module,
              to_version: mod.to_version,
              action: :restore
            }
          end),
        restore_points: [],
        emergency_stop: true
      }
    }
  end

  defp display_rollback_plan(plan, _opts) do
    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("ROLLBACK PLAN")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("\n📋 Modules to rollback:")

    plan.rollback_strategy.steps
    |> Enum.with_index(1)
    |> Enum.each(fn {step, index} ->
      module_info = Enum.find(plan.modules, &(&1.module == step.module))

      from_ver = if module_info, do: module_info.from_version, else: "unknown"
      to_ver = step.to_version

      Mix.shell().info("  #{index}. #{inspect(step.module)}")
      Mix.shell().info("      Current: #{from_ver}")
      Mix.shell().info("      Restore to: #{to_ver}")
    end)

    Mix.shell().info(
      "\n⚠️  Emergency stop: #{if plan.rollback_strategy.emergency_stop, do: "ENABLED", else: "disabled"}"
    )
  end

  defp confirm_rollback(plan) do
    Mix.shell().info("\n⚠️  This will rollback #{length(plan.modules)} modules")
    Mix.shell().info("    to their previous versions")

    if plan.rollback_strategy.emergency_stop do
      Mix.shell().info("\n    Emergency stop is ENABLED")
      Mix.shell().info("    System will halt on first error")
    end

    Mix.shell().prompt("\nProceed with rollback? (yes/no)") |> String.trim() |> String.downcase() ==
      "yes"
  end

  defp display_success(result, duration_ms) do
    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("✓ ROLLBACK COMPLETED")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("\n📊 Results:")
    Mix.shell().info("  Duration: #{duration_ms}ms")
    Mix.shell().info("  Modules rolled back: #{length(result.modules_rolled_back)}")
    Mix.shell().info("\n📝 Rolled back modules:")

    Enum.each(result.modules_rolled_back, fn module ->
      Mix.shell().info("    ✓ #{inspect(module)}")
    end)

    Mix.shell().info("\n  Original error: #{inspect(result.original_error)}")
  end

  defp run_post_rollback_checks do
    Mix.shell().info("\n🔍 Running post-rollback health checks...")

    case Safety.assess_health() do
      :healthy ->
        Mix.shell().info("✓ System health: 🟢 HEALTHY")
        Mix.shell().info("\n✅ Rollback completed and system verified")

      :degraded ->
        Mix.shell().info("⚠️  System health: 🟡 DEGRADED")
        Mix.shell().info("    System functional but may need attention")

      :unhealthy ->
        Mix.shell().error("⚠️  System health: 🟠 UNHEALTHY")
        Mix.shell().error("    System has issues, manual review recommended")

      :critical ->
        Mix.shell().error("🔴 System health: CRITICAL")
        Mix.shell().error("    Immediate attention required")
    end
  end

  defp get_module_version(module) do
    if Code.ensure_loaded?(module) do
      case module.module_info(:attributes) |> Keyword.get(:vsn, []) |> List.first() do
        nil -> {:error, :no_version}
        vsn when is_binary(vsn) -> {:ok, vsn}
        vsn -> {:ok, inspect(vsn)}
      end
    else
      {:error, :not_loaded}
    end
  rescue
    _ -> {:error, :not_loaded}
  end

  defp format_health_status(:healthy), do: "🟢 HEALTHY"
  defp format_health_status(:degraded), do: "🟡 DEGRADED"
  defp format_health_status(:unhealthy), do: "🟠 UNHEALTHY"
  defp format_health_status(:critical), do: "🔴 CRITICAL"
end
