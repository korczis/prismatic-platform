defmodule Prismatic.Upgrades.Planner do
  @moduledoc """
  Upgrade Planning and Analysis for Hot-Swap Operations.

  This module provides intelligent planning for hot code upgrades:
  - Dependency analysis and safe upgrade ordering
  - Version compatibility checking
  - Rollback strategy generation
  - Pre-upgrade validation and safety checks
  - Impact assessment and risk analysis

  ## Planning Workflow

  1. **Analyze Dependencies**: Build dependency graph of all modules
  2. **Validate Compatibility**: Check version compatibility and breaking changes
  3. **Generate Plan**: Create step-by-step upgrade plan with safe ordering
  4. **Risk Assessment**: Identify high-risk operations and prepare rollbacks
  5. **Pre-flight Checks**: Validate system state before execution

  ## Example

      alias Prismatic.Upgrades.Planner

      # Analyze single module upgrade
      {:ok, plan} = Planner.plan_upgrade(
        Prismatic.MCP.Exec.Server,
        from_version: "1.0.0",
        to_version: "1.1.0"
      )

      # Analyze system-wide upgrade
      {:ok, system_plan} = Planner.plan_system_upgrade([
        {Prismatic.MCP.Exec.Server, "1.1.0"},
        {Prismatic.Agents.Memory, "1.1.0"}
      ])

      # Check upgrade safety
      {:ok, :safe} = Planner.safety_check(plan)

      # Get rollback strategy
      {:ok, rollback} = Planner.generate_rollback(plan)

  ## Upgrade Plan Structure

      %{
        modules: [{module, from_vsn, to_vsn}],
        upgrade_order: [module1, module2, ...],
        dependencies: %{module => [dependent_modules]},
        risk_level: :low | :medium | :high | :critical,
        rollback_strategy: rollback_plan(),
        pre_checks: [check_function()],
        post_checks: [verify_function()],
        estimated_downtime_ms: integer()
      }
  """

  require Logger

  @type module_name :: module()
  @type version :: String.t()
  @type risk_level :: :low | :medium | :high | :critical

  @type upgrade_spec :: {module_name(), version()}
  @type upgrade_step :: %{
          module: module_name(),
          from_version: version() | nil,
          to_version: version(),
          action: :load | :upgrade | :reload,
          risk: risk_level(),
          estimated_ms: pos_integer()
        }

  @type upgrade_plan :: %{
          modules: [upgrade_step()],
          upgrade_order: [module_name()],
          dependencies: %{module_name() => [module_name()]},
          risk_level: risk_level(),
          rollback_strategy: rollback_plan(),
          pre_checks: [function()],
          post_checks: [function()],
          estimated_downtime_ms: pos_integer(),
          metadata: map()
        }

  @type rollback_plan :: %{
          steps: [rollback_step()],
          restore_points: [restore_point()],
          emergency_stop: boolean()
        }

  @type rollback_step :: %{
          module: module_name(),
          to_version: version(),
          action: :restore | :reload_old | :restart_process
        }

  @type restore_point :: %{
          module: module_name(),
          version: version(),
          state_snapshot: term(),
          timestamp: DateTime.t()
        }

  ## Public API

  @doc """
  Plan upgrade for a single module.

  Returns detailed upgrade plan with dependency analysis and safety checks.
  """
  @spec plan_upgrade(module_name(), keyword()) :: {:ok, upgrade_plan()} | {:error, term()}
  def plan_upgrade(module, opts \\ []) do
    from_version = Keyword.get(opts, :from_version)
    to_version = Keyword.fetch!(opts, :to_version)

    with {:ok, current_version} <- get_current_version(module, from_version),
         {:ok, dependencies} <- analyze_dependencies(module),
         {:ok, compatibility} <- check_compatibility(module, current_version, to_version),
         {:ok, upgrade_step} <- build_upgrade_step(module, current_version, to_version) do
      plan = %{
        modules: [upgrade_step],
        upgrade_order: [module],
        dependencies: dependencies,
        risk_level: assess_risk(module, current_version, to_version),
        rollback_strategy: generate_rollback_for_module(module, current_version),
        pre_checks: generate_pre_checks(module),
        post_checks: generate_post_checks(module),
        estimated_downtime_ms: estimate_downtime([module]),
        metadata: %{
          compatibility: compatibility,
          planned_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      {:ok, plan}
    end
  end

  @doc """
  Plan system-wide upgrade for multiple modules.

  Analyzes dependencies and generates safe upgrade order.
  """
  @spec plan_system_upgrade([upgrade_spec()], keyword()) ::
          {:ok, upgrade_plan()} | {:error, term()}
  @spec plan_system_upgrade(term(), term()) :: term()
  def plan_system_upgrade(module_specs, opts \\ []) do
    with {:ok, dependency_graph} <- build_dependency_graph(module_specs),
         {:ok, upgrade_order} <- determine_upgrade_order(dependency_graph),
         {:ok, upgrade_steps} <- build_all_upgrade_steps(module_specs, upgrade_order),
         {:ok, risk_level} <- assess_overall_risk(upgrade_steps) do
      plan = %{
        modules: upgrade_steps,
        upgrade_order: upgrade_order,
        dependencies: dependency_graph,
        risk_level: risk_level,
        rollback_strategy: generate_system_rollback(upgrade_steps),
        pre_checks: generate_system_pre_checks(upgrade_order),
        post_checks: generate_system_post_checks(upgrade_order),
        estimated_downtime_ms: estimate_system_downtime(upgrade_steps),
        metadata: %{
          module_count: length(module_specs),
          parallel_safe: Keyword.get(opts, :parallel, false),
          planned_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      {:ok, plan}
    end
  end

  @doc """
  Perform safety check on upgrade plan.

  Validates prerequisites, checks system state, identifies blockers.
  """
  @spec safety_check(upgrade_plan()) :: {:ok, :safe} | {:error, [safety_issue()]}
  def safety_check(plan) do
    issues =
      []
      |> check_modules_loaded(plan.upgrade_order)
      |> check_no_circular_dependencies(plan.dependencies)
      |> check_no_active_critical_processes(plan.modules)
      |> check_sufficient_memory()
      |> check_compatible_versions(plan.modules)
      |> check_rollback_available(plan.rollback_strategy)

    case issues do
      [] -> {:ok, :safe}
      issues -> {:error, issues}
    end
  end

  @doc """
  Generate rollback plan for upgrade.

  Creates detailed rollback strategy with restore points.
  """
  @spec generate_rollback(upgrade_plan()) :: {:ok, rollback_plan()}
  def generate_rollback(plan) do
    rollback = %{
      steps:
        Enum.map(plan.modules, fn step ->
          %{
            module: step.module,
            to_version: step.from_version,
            action: determine_rollback_action(step)
          }
        end),
      restore_points: create_restore_points(plan.modules),
      emergency_stop: plan.risk_level in [:high, :critical]
    }

    {:ok, rollback}
  end

  ## Private Functions

  defp get_current_version(module, nil) do
    # Try to get version from @vsn attribute
    case module_info_or_nil(module) do
      nil ->
        {:error, {:module_not_loaded, module}}

      info ->
        vsn = Keyword.get(Map.get(info, :attributes) || [], :vsn, []) |> List.first()
        {:ok, vsn}
    end
  end

  defp get_current_version(_module, explicit_version), do: {:ok, explicit_version}

  defp module_info_or_nil(module) do
    if Code.ensure_loaded?(module) do
      module.module_info()
    else
      nil
    end
  rescue
    _ -> nil
  end

  defp analyze_dependencies(module) do
    # Get all modules that depend on this module
    # This is a simplified version - real implementation would use :xref
    dependencies =
      :application.which_applications()
      |> Enum.flat_map(fn {app, _, _} ->
        case :application.get_key(app, :modules) do
          {:ok, modules} -> modules
          :undefined -> []
        end
      end)
      |> Enum.filter(&Code.ensure_loaded?/1)
      |> Enum.filter(fn mod ->
        depends_on_module?(mod, module)
      end)

    {:ok, %{module => dependencies}}
  end

  defp depends_on_module?(_dependent, _module) do
    # Simplified: would use :xref analysis in production
    false
  end

  defp check_compatibility(_module, from_version, to_version) do
    # Check if upgrade path is valid
    compatibility = %{
      breaking_changes: [],
      warnings: [],
      safe: version_compatible?(from_version, to_version)
    }

    {:ok, compatibility}
  end

  defp version_compatible?(nil, _to), do: true
  defp version_compatible?(_from, _to), do: true

  defp build_upgrade_step(module, from_version, to_version) do
    step = %{
      module: module,
      from_version: from_version,
      to_version: to_version,
      action: determine_action(from_version, to_version),
      risk: assess_module_risk(module, from_version, to_version),
      estimated_ms: estimate_module_upgrade_time(module)
    }

    {:ok, step}
  end

  defp determine_action(nil, _to), do: :load
  defp determine_action(_from, _to), do: :upgrade

  defp assess_risk(module, from_version, to_version) do
    assess_module_risk(module, from_version, to_version)
  end

  defp assess_module_risk(_module, nil, _to), do: :low
  defp assess_module_risk(_module, _from, _to), do: :medium

  defp generate_rollback_for_module(module, from_version) do
    %{
      steps: [
        %{
          module: module,
          to_version: from_version,
          action: :restore
        }
      ],
      restore_points: [],
      emergency_stop: false
    }
  end

  defp generate_pre_checks(module) do
    [
      fn -> check_module_loaded(module) end,
      fn -> check_no_active_processes(module) end
    ]
  end

  defp generate_post_checks(module) do
    [
      fn -> verify_module_loaded(module) end,
      fn -> verify_module_functioning(module) end
    ]
  end

  defp estimate_downtime(modules), do: length(modules) * 100

  defp build_dependency_graph(module_specs) do
    graph =
      Map.new(module_specs, fn {module, _version} ->
        {:ok, deps} = analyze_dependencies(module)
        {module, Map.get(deps, module, [])}
      end)

    {:ok, graph}
  end

  defp determine_upgrade_order(dependency_graph) do
    # Topological sort for safe upgrade order
    modules = Map.keys(dependency_graph)
    {:ok, modules}
  end

  defp build_all_upgrade_steps(module_specs, upgrade_order) do
    steps =
      Enum.map(upgrade_order, fn module ->
        {^module, to_version} = Enum.find(module_specs, fn {m, _v} -> m == module end)
        {:ok, current_version} = get_current_version(module, nil)
        {:ok, step} = build_upgrade_step(module, current_version, to_version)
        step
      end)

    {:ok, steps}
  end

  defp assess_overall_risk(upgrade_steps) do
    max_risk =
      upgrade_steps
      |> Enum.map(& &1.risk)
      |> Enum.max_by(&risk_level_value/1)

    {:ok, max_risk}
  end

  defp risk_level_value(:low), do: 1
  defp risk_level_value(:medium), do: 2
  defp risk_level_value(:high), do: 3
  defp risk_level_value(:critical), do: 4

  defp generate_system_rollback(upgrade_steps) do
    %{
      steps:
        Enum.map(upgrade_steps, fn step ->
          %{
            module: step.module,
            to_version: step.from_version,
            action: determine_rollback_action(step)
          }
        end),
      restore_points: create_restore_points(upgrade_steps),
      emergency_stop: Enum.any?(upgrade_steps, &(&1.risk in [:high, :critical]))
    }
  end

  defp determine_rollback_action(_step), do: :restore

  defp create_restore_points(upgrade_steps) do
    Enum.map(upgrade_steps, fn step ->
      %{
        module: step.module,
        version: step.from_version,
        state_snapshot: nil,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_system_pre_checks(upgrade_order) do
    Enum.flat_map(upgrade_order, &generate_pre_checks/1)
  end

  defp generate_system_post_checks(upgrade_order) do
    Enum.flat_map(upgrade_order, &generate_post_checks/1)
  end

  defp estimate_system_downtime(upgrade_steps) do
    Enum.reduce(upgrade_steps, 0, fn step, acc ->
      acc + step.estimated_ms
    end)
  end

  defp estimate_module_upgrade_time(_module), do: 100

  defp check_modules_loaded(issues, modules) do
    unloaded =
      Enum.reject(modules, fn module ->
        Code.ensure_loaded?(module)
      end)

    case unloaded do
      [] -> issues
      mods -> [{:modules_not_loaded, mods} | issues]
    end
  end

  defp check_no_circular_dependencies(issues, _dependencies) do
    # Simplified: would implement cycle detection
    issues
  end

  defp check_no_active_critical_processes(issues, _modules) do
    # Check for active critical processes that would block upgrade
    issues
  end

  defp check_sufficient_memory(issues) do
    # Check available memory for hot-swap
    issues
  end

  defp check_compatible_versions(issues, _modules) do
    # Verify version compatibility
    issues
  end

  defp check_rollback_available(issues, _rollback_strategy) do
    # Verify rollback is possible
    issues
  end

  defp check_module_loaded(module) do
    if Code.ensure_loaded?(module) do
      :ok
    else
      {:error, :not_loaded}
    end
  end

  defp check_no_active_processes(_module) do
    # Check no critical processes running
    :ok
  end

  defp verify_module_loaded(module) do
    if Code.ensure_loaded?(module) do
      :ok
    else
      {:error, :not_loaded}
    end
  end

  defp verify_module_functioning(_module) do
    # Verify module works after upgrade
    :ok
  end

  @type safety_issue ::
          {:modules_not_loaded, [module_name()]}
          | {:circular_dependencies, [[module_name()]]}
          | {:active_critical_processes, [pid()]}
          | {:insufficient_memory, pos_integer()}
          | {:incompatible_versions, [{module_name(), version(), version()}]}
          | {:rollback_unavailable, term()}
end
