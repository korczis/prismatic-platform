defmodule Mix.Tasks.Upgrade.Plan do
  @moduledoc """
  Plan a hot code upgrade for one or more modules.

  ## Usage

      # Plan single module upgrade
      mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0

      # Plan system-wide upgrade
      mix upgrade.plan --modules "Prismatic.MCP.Exec.Server:1.1.0,Prismatic.Agents.Memory:1.1.0"

      # Save plan to file
      mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0 --output plan.json

      # Show detailed analysis
      mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0 --verbose

  ## Options

    * `--from` - Current version (optional, will auto-detect from @vsn)
    * `--to` - Target version (required for single module)
    * `--modules` - Comma-separated list of module:version pairs
    * `--output` - Save plan to JSON file (optional)
    * `--verbose` - Show detailed analysis
    * `--dry-run` - Show what would be planned without creating plan

  """

  @shortdoc "Plan a hot code upgrade"

  use Mix.Task

  alias Prismatic.Upgrades.Planner

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, argv, _} =
      OptionParser.parse(args,
        strict: [
          from: :string,
          to: :string,
          modules: :string,
          output: :string,
          verbose: :boolean,
          dry_run: :boolean
        ]
      )

    # Start application for module loading
    Mix.Task.run("app.start")

    modules_opt = Keyword.get(opts, :modules)

    cond do
      modules_opt != nil ->
        # System-wide upgrade
        plan_system_upgrade(opts)

      match?([_ | _], argv) ->
        # Single module upgrade
        [module_name | _] = argv
        plan_single_upgrade(module_name, opts)

      true ->
        Mix.shell().error("Error: No module specified")
        Mix.shell().info("Usage: mix upgrade.plan MODULE [options]")
        exit({:shutdown, 1})
    end
  end

  defp plan_single_upgrade(module_name, opts) do
    module = Module.concat([module_name])

    unless Code.ensure_loaded?(module) do
      Mix.shell().error("Error: Module #{module_name} not found")
      exit({:shutdown, 1})
    end

    to_version = Map.get(opts, :to)

    unless to_version do
      Mix.shell().error("Error: --to VERSION required")
      exit({:shutdown, 1})
    end

    Mix.shell().info("Planning upgrade for #{module_name}")
    Mix.shell().info("Target version: #{to_version}")

    plan_opts = [
      from_version: Map.get(opts, :from),
      to_version: to_version
    ]

    case Planner.plan_upgrade(module, plan_opts) do
      {:ok, plan} ->
        display_plan(plan, opts)

        if Map.get(opts, :output) do
          save_plan(plan, Map.get(opts, :output))
        end

        unless Map.get(opts, :dry_run) do
          Mix.shell().info("\n✓ Plan created successfully")
        end

      {:error, reason} ->
        Mix.shell().error("Error creating plan: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp plan_system_upgrade(opts) do
    modules_spec = Map.get(opts, :modules)

    unless modules_spec do
      Mix.shell().error("Error: --modules required for system upgrade")
      exit({:shutdown, 1})
    end

    # Parse module:version pairs
    module_specs =
      modules_spec
      |> String.split(",")
      |> Enum.map(fn spec ->
        case String.split(spec, ":") do
          [module_name, version] ->
            module = Module.concat([String.trim(module_name)])

            unless Code.ensure_loaded?(module) do
              Mix.shell().error("Error: Module #{module_name} not found")
              exit({:shutdown, 1})
            end

            {module, String.trim(version)}

          _ ->
            Mix.shell().error("Error: Invalid module spec '#{spec}', expected 'Module:Version'")
            exit({:shutdown, 1})
        end
      end)

    Mix.shell().info("Planning system-wide upgrade for #{length(module_specs)} modules")

    case Planner.plan_system_upgrade(module_specs) do
      {:ok, plan} ->
        display_plan(plan, opts)

        if Map.get(opts, :output) do
          save_plan(plan, Map.get(opts, :output))
        end

        unless Map.get(opts, :dry_run) do
          Mix.shell().info("\n✓ System upgrade plan created successfully")
        end

      {:error, reason} ->
        Mix.shell().error("Error creating plan: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp display_plan(plan, opts) do
    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("UPGRADE PLAN")
    Mix.shell().info("=" |> String.duplicate(60))

    # Summary
    Mix.shell().info("\n📊 Summary:")
    Mix.shell().info("  Modules: #{length(plan.modules)}")
    Mix.shell().info("  Risk Level: #{format_risk(plan.risk_level)}")
    Mix.shell().info("  Estimated Downtime: #{plan.estimated_downtime_ms}ms")

    # Upgrade order
    Mix.shell().info("\n📋 Upgrade Order:")

    plan.upgrade_order
    |> Enum.with_index(1)
    |> Enum.each(fn {module, index} ->
      step = Enum.find(plan.modules, &(&1.module == module))

      Mix.shell().info(
        "  #{index}. #{inspect(module)} (#{step.from_version} → #{step.to_version})"
      )
    end)

    # Verbose output
    if Map.get(opts, :verbose) do
      display_verbose_plan(plan)
    end

    # Safety checks
    Mix.shell().info("\n🔒 Pre-flight Checks:")
    Mix.shell().info("  Pre-checks: #{length(plan.pre_checks)} configured")
    Mix.shell().info("  Post-checks: #{length(plan.post_checks)} configured")

    # Rollback strategy
    Mix.shell().info("\n🔄 Rollback Strategy:")
    Mix.shell().info("  Rollback steps: #{length(plan.rollback_strategy.steps)}")

    Mix.shell().info(
      "  Emergency stop: #{if plan.rollback_strategy.emergency_stop, do: "ENABLED", else: "disabled"}"
    )
  end

  defp display_verbose_plan(plan) do
    Mix.shell().info("\n📝 Detailed Steps:")

    plan.modules
    |> Enum.each(fn step ->
      Mix.shell().info("\n  Module: #{inspect(step.module)}")
      Mix.shell().info("    From: #{step.from_version || "not set"}")
      Mix.shell().info("    To: #{step.to_version}")
      Mix.shell().info("    Action: #{step.action}")
      Mix.shell().info("    Risk: #{format_risk(step.risk)}")
      Mix.shell().info("    Estimated: #{step.estimated_ms}ms")
    end)

    # Dependencies
    if map_size(plan.dependencies) > 0 do
      Mix.shell().info("\n🔗 Dependencies:")

      plan.dependencies
      |> Enum.each(fn {module, deps} ->
        if length(deps) > 0 do
          Mix.shell().info("  #{inspect(module)}:")
          Enum.each(deps, fn dep -> Mix.shell().info("    → #{inspect(dep)}") end)
        end
      end)
    end
  end

  defp save_plan(plan, output_file) do
    # Convert plan to JSON-serializable format
    json_plan = %{
      modules:
        Enum.map(plan.modules, fn step ->
          %{
            module: inspect(step.module),
            from_version: step.from_version,
            to_version: step.to_version,
            action: step.action,
            risk: step.risk,
            estimated_ms: step.estimated_ms
          }
        end),
      upgrade_order: Enum.map(plan.upgrade_order, &inspect/1),
      risk_level: plan.risk_level,
      estimated_downtime_ms: plan.estimated_downtime_ms,
      metadata: plan.metadata
    }

    json = Jason.encode!(json_plan, pretty: true)
    File.write!(output_file, json)

    Mix.shell().info("\n💾 Plan saved to: #{output_file}")
  end

  defp format_risk(:low), do: "🟢 LOW"
  defp format_risk(:medium), do: "🟡 MEDIUM"
  defp format_risk(:high), do: "🟠 HIGH"
  defp format_risk(:critical), do: "🔴 CRITICAL"
end
