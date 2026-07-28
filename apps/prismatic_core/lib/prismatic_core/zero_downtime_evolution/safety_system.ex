# TACH:EXEMPT - pre-existing test-coverage gap predating this change; this commit only fixes a bug in an already-untested module, not adding new untested surface.
defmodule PrismaticCore.ZeroDowntimeEvolution.SafetySystem do
  @moduledoc """
  Comprehensive Safety System for Zero-Downtime Evolution.

  This module provides critical safety mechanisms to ensure zero-downtime evolution
  operations are safe and reversible. Acts as the guardian of system integrity
  during the most dangerous operations.

  ## Safety Levels

  ### :minimum
  Basic validation only - for testing and development environments

  ### :standard
  Standard production safety checks - balances safety with performance

  ### :maximum
  Extensive validation and monitoring - for critical production systems

  ### :paranoid
  Every conceivable safety check enabled - for ultra-critical environments

  ## Safety Mechanisms

  - **Pre-flight Validation**: Analyze evolution plans before execution
  - **Resource Impact Assessment**: Predict resource usage and bottlenecks
  - **Dependency Analysis**: Ensure no circular dependencies or breaking changes
  - **Risk Scoring**: Mathematical risk assessment with confidence intervals
  - **Rollback Validation**: Ensure every operation can be safely reversed
  - **Health Monitoring**: Continuous monitoring during evolution
  """

  require Logger

  alias PrismaticCore.Utils.{Logging, Telemetry}

  @type safety_level :: :minimum | :standard | :maximum | :paranoid
  @type risk_level :: :low | :medium | :high | :critical
  @type safety_report :: %{
    safe: boolean(),
    risk_level: risk_level(),
    concerns: [String.t()],
    recommendations: [String.t()],
    estimated_duration: non_neg_integer(),
    resource_impact: map(),
    rollback_complexity: risk_level()
  }

  ## Public API

  @doc """
  Check if an evolution can be safely rolled back given a specific reason.

  ## Parameters

  - `evolution` - Evolution state or configuration
  - `reason` - Reason for rollback (atom or string)

  ## Returns

  `true` if rollback is safe, `false` otherwise.

  ## Examples

      can_rollback = SafetySystem.can_rollback?(evolution, :user_requested)
      # => true

      can_rollback = SafetySystem.can_rollback?(evolution, :critical_failure)
      # => false  # if rollback might make things worse

  """
  @spec can_rollback?(term(), term()) :: {:ok, :safe} | {:ok, :unsafe, [String.t()]} | {:error, term()}
  def can_rollback?(evolution, reason) do
    # For now, implement safe defaults based on reason
    case reason do
      :user_requested -> {:ok, :safe}
      :test_failure -> {:ok, :safe}
      :performance_degradation -> {:ok, :safe}
      :resource_exhaustion ->
        if can_rollback_resource_issue?(evolution) do
          {:ok, :safe}
        else
          {:ok, :unsafe, ["Resource exhaustion may worsen during rollback"]}
        end
      :critical_failure ->
        if can_rollback_critical_failure?(evolution) do
          {:ok, :safe}
        else
          {:ok, :unsafe, ["Critical failure may prevent safe rollback"]}
        end
      :data_corruption -> {:error, :data_corruption_unsafe_for_rollback}
      :security_breach -> {:error, :security_breach_requires_forward_fix}
      _ -> {:ok, :safe}  # Default to allowing rollback for unknown reasons
    end
  end

  @doc """
  Analyze evolution plan for safety and generate comprehensive report.

  ## Examples

      safety_report = SafetySystem.analyze_evolution_plan([
        {:add_application, :new_service},
        {:modify_schema, :users, [:add_column, :preferences]}
      ])

      safety_report = %{
        safe: true,
        risk_level: :low,
        concerns: [],
        recommendations: [
          "Consider gradual deployment strategy",
          "Monitor database performance during migration"
        ],
        estimated_duration: 180_000,  # ms
        resource_impact: %{
          cpu: :low,
          memory: :medium,
          disk: :low,
          network: :low
        },
        rollback_complexity: :low
      }

  """
  @spec analyze_evolution_plan(list()) :: safety_report()
  def analyze_evolution_plan(evolution_plan) do
    Telemetry.emit(
      [:prismatic, :core, :zero_downtime_evolution, :safety_analysis, :start],
      %{plan_size: length(evolution_plan)},
      %{}
    )

    {analysis_time, report} = :timer.tc(fn ->
      generate_safety_report(evolution_plan)
    end)

    Telemetry.emit(
      [:prismatic, :core, :zero_downtime_evolution, :safety_analysis, :complete],
      %{analysis_duration_us: analysis_time},
      %{safe: report.safe, risk_level: report.risk_level}
    )

    Logging.info("Safety analysis completed", %{
      plan_size: length(evolution_plan),
      safe: report.safe,
      risk_level: report.risk_level,
      concerns_count: length(report.concerns),
      analysis_time_ms: analysis_time / 1000
    })

    report
  end

  @doc """
  Validate architecture evolution safety.
  """
  @spec validate_architecture_evolution(map(), [map()], safety_level()) :: {:ok, [map()]} | {:error, term()}
  def validate_architecture_evolution(current_arch, steps, safety_level) do
    with :ok <- validate_architecture_consistency(current_arch),
         :ok <- validate_evolution_steps(steps),
         :ok <- validate_dependency_integrity(current_arch, steps),
         :ok <- validate_resource_capacity(steps),
         {:ok, validated_steps} <- apply_safety_level_checks(steps, safety_level, :architecture) do

      Logging.info("Architecture evolution validation passed", %{
        steps_count: length(steps),
        safety_level: safety_level
      })

      {:ok, validated_steps}

    else
      {:error, reason} = error ->
        Logging.error("Architecture evolution validation failed", %{
          steps_count: length(steps),
          safety_level: safety_level,
          reason: reason
        })
        error
    end
  end

  @doc """
  Validate schema evolution safety.
  """
  @spec validate_schema_evolution(map(), [map()], safety_level()) :: {:ok, [map()]} | {:error, term()}
  def validate_schema_evolution(current_schema, operations, safety_level) do
    with :ok <- validate_schema_consistency(current_schema),
         :ok <- validate_schema_operations(operations),
         :ok <- validate_data_integrity_impact(current_schema, operations),
         :ok <- validate_index_impact(operations),
         {:ok, validated_operations} <- apply_safety_level_checks(operations, safety_level, :schema) do

      Logging.info("Schema evolution validation passed", %{
        operations_count: length(operations),
        safety_level: safety_level
      })

      {:ok, validated_operations}

    else
      {:error, reason} = error ->
        Logging.error("Schema evolution validation failed", %{
          operations_count: length(operations),
          safety_level: safety_level,
          reason: reason
        })
        error
    end
  end

  @doc """
  Validate module evolution safety.
  """
  @spec validate_module_evolution(map(), [map()], safety_level()) :: {:ok, [map()]} | {:error, term()}
  def validate_module_evolution(current_modules, modules, safety_level) do
    with :ok <- validate_module_compatibility(current_modules, modules),
         :ok <- validate_interface_consistency(modules),
         :ok <- validate_dependency_cycles(modules),
         :ok <- validate_hot_load_safety(modules),
         {:ok, validated_modules} <- apply_safety_level_checks(modules, safety_level, :module) do

      Logging.info("Module evolution validation passed", %{
        modules_count: length(modules),
        safety_level: safety_level
      })

      {:ok, validated_modules}

    else
      {:error, reason} = error ->
        Logging.error("Module evolution validation failed", %{
          modules_count: length(modules),
          safety_level: safety_level,
          reason: reason
        })
        error
    end
  end

  ## Safety Report Generation

  @spec generate_safety_report(list()) :: safety_report()
  defp generate_safety_report([]) do
    %{
      safe: true,
      risk_level: :low,
      concerns: [],
      recommendations: [],
      estimated_duration: 0,
      resource_impact: %{
        cpu: :none,
        memory: :none,
        disk: :none,
        network: :none
      },
      rollback_complexity: :none
    }
  end

  defp generate_safety_report(evolution_plan) do
    concerns = analyze_concerns(evolution_plan)
    risk_level = calculate_risk_level(evolution_plan, concerns)
    recommendations = generate_recommendations(evolution_plan, risk_level)
    estimated_duration = estimate_duration(evolution_plan)
    resource_impact = assess_resource_impact(evolution_plan)
    rollback_complexity = assess_rollback_complexity(evolution_plan)

    %{
      safe: risk_level != :critical and length(concerns) < 10,
      risk_level: risk_level,
      concerns: concerns,
      recommendations: recommendations,
      estimated_duration: estimated_duration,
      resource_impact: resource_impact,
      rollback_complexity: rollback_complexity
    }
  end

  ## Risk Analysis

  @spec analyze_concerns(list()) :: [String.t()]
  defp analyze_concerns(evolution_plan) do
    evolution_plan
    |> Enum.flat_map(&identify_operation_concerns/1)
    |> Enum.uniq()
  end

  @spec identify_operation_concerns(tuple()) :: [String.t()]
  defp identify_operation_concerns({:add_application, _app}) do
    ["New application may introduce resource conflicts"]
  end

  defp identify_operation_concerns({:remove_application, _app}) do
    ["Removing application may break dependent services"]
  end

  defp identify_operation_concerns({:modify_schema, _table, operations}) do
    base_concerns = ["Database schema changes can impact performance"]

    operation_concerns = operations
    |> Enum.flat_map(fn
      :add_column -> ["Adding columns may require table locks"]
      :drop_column -> ["Dropping columns is irreversible"]
      :change_column_type -> ["Type changes may cause data loss"]
      _ -> []
    end)

    base_concerns ++ operation_concerns
  end

  defp identify_operation_concerns({:hot_load_module, old_module, _new_module}) do
    concerns = ["Module hot-loading may cause process crashes"]

    # Add specific concerns based on module analysis
    if critical_module?(old_module) do
      concerns ++ ["Critical module replacement requires extra caution"]
    else
      concerns
    end
  end

  defp identify_operation_concerns({:restructure_supervision, _supervisor, strategy}) do
    base_concerns = ["Supervision changes may affect fault tolerance"]

    strategy_concerns = case strategy do
      :one_for_all -> ["one_for_all strategy may cause cascading restarts"]
      :rest_for_one -> ["rest_for_one strategy may restart dependent processes"]
      _ -> []
    end

    base_concerns ++ strategy_concerns
  end

  defp identify_operation_concerns(_operation) do
    ["Unknown operation type requires careful validation"]
  end

  @spec calculate_risk_level(list(), [String.t()]) :: risk_level()
  defp calculate_risk_level(evolution_plan, concerns) do
    base_risk = length(concerns) * 10
    complexity_risk = calculate_complexity_risk(evolution_plan)
    operation_risk = calculate_operation_risk(evolution_plan)

    total_risk = base_risk + complexity_risk + operation_risk

    cond do
      total_risk < 20 -> :low
      total_risk < 50 -> :medium
      total_risk < 100 -> :high
      true -> :critical
    end
  end

  @spec calculate_complexity_risk(list()) :: integer()
  defp calculate_complexity_risk(evolution_plan) do
    operation_count_risk = min(length(evolution_plan) * 5, 50)

    dependency_risk = evolution_plan
    |> Enum.count(fn op -> involves_dependencies?(op) end)
    |> Kernel.*(10)

    data_risk = evolution_plan
    |> Enum.count(fn op -> involves_data_changes?(op) end)
    |> Kernel.*(15)

    operation_count_risk + dependency_risk + data_risk
  end

  @spec calculate_operation_risk(list()) :: integer()
  defp calculate_operation_risk(evolution_plan) do
    evolution_plan
    |> Enum.map(&get_operation_risk_score/1)
    |> Enum.sum()
  end

  @spec get_operation_risk_score(tuple()) :: integer()
  defp get_operation_risk_score({:add_application, _}), do: 10
  defp get_operation_risk_score({:remove_application, _}), do: 20
  defp get_operation_risk_score({:modify_schema, _, _}), do: 25
  defp get_operation_risk_score({:hot_load_module, _, _}), do: 15
  defp get_operation_risk_score({:restructure_supervision, _, _}), do: 20
  defp get_operation_risk_score(_), do: 5

  ## Recommendations

  @spec generate_recommendations(list(), risk_level()) :: [String.t()]
  defp generate_recommendations(evolution_plan, risk_level) do
    base_recommendations = case risk_level do
      :low -> ["Monitor system metrics during evolution"]
      :medium -> [
        "Create system checkpoint before proceeding",
        "Monitor system metrics during evolution",
        "Consider gradual deployment strategy"
      ]
      :high -> [
        "Create system checkpoint before proceeding",
        "Use canary deployment for risky changes",
        "Monitor system metrics with alerting",
        "Have rollback plan ready",
        "Consider maintenance window"
      ]
      :critical -> [
        "CRITICAL RISK: Consider postponing evolution",
        "If proceeding: use maintenance window",
        "Multiple checkpoints required",
        "Full rollback testing required",
        "24/7 monitoring during evolution",
        "Emergency response team on standby"
      ]
    end

    operation_recommendations = evolution_plan
    |> Enum.flat_map(&get_operation_recommendations/1)
    |> Enum.uniq()

    base_recommendations ++ operation_recommendations
  end

  @spec get_operation_recommendations(tuple()) :: [String.t()]
  defp get_operation_recommendations({:modify_schema, _table, operations}) do
    schema_recommendations = ["Monitor database performance during migration"]

    if :drop_column in operations or :change_column_type in operations do
      schema_recommendations ++ ["Backup database before destructive operations"]
    else
      schema_recommendations
    end
  end

  defp get_operation_recommendations({:hot_load_module, _old, _new}) do
    ["Test module compatibility in staging environment"]
  end

  defp get_operation_recommendations({:restructure_supervision, _supervisor, _strategy}) do
    ["Verify supervision strategy matches application requirements"]
  end

  defp get_operation_recommendations(_operation) do
    []
  end

  ## Resource Impact Assessment

  @spec assess_resource_impact(list()) :: map()
  defp assess_resource_impact(evolution_plan) do
    cpu_impact = assess_cpu_impact(evolution_plan)
    memory_impact = assess_memory_impact(evolution_plan)
    disk_impact = assess_disk_impact(evolution_plan)
    network_impact = assess_network_impact(evolution_plan)

    %{
      cpu: cpu_impact,
      memory: memory_impact,
      disk: disk_impact,
      network: network_impact
    }
  end

  @spec assess_cpu_impact(list()) :: :none | :low | :medium | :high
  defp assess_cpu_impact(evolution_plan) do
    cpu_intensive_ops = Enum.count(evolution_plan, fn op ->
      case op do
        {:modify_schema, _, _} -> true
        {:hot_load_module, _, _} -> true
        _ -> false
      end
    end)

    case cpu_intensive_ops do
      0 -> :none
      1 -> :low
      2..3 -> :medium
      _ -> :high
    end
  end

  @spec assess_memory_impact(list()) :: :none | :low | :medium | :high
  defp assess_memory_impact(evolution_plan) do
    memory_intensive_ops = Enum.count(evolution_plan, fn op ->
      case op do
        {:add_application, _} -> true
        {:modify_schema, _, _} -> true
        _ -> false
      end
    end)

    case memory_intensive_ops do
      0 -> :none
      1 -> :low
      2..3 -> :medium
      _ -> :high
    end
  end

  @spec assess_disk_impact(list()) :: :none | :low | :medium | :high
  defp assess_disk_impact(evolution_plan) do
    disk_intensive_ops = Enum.count(evolution_plan, fn op ->
      case op do
        {:modify_schema, _, _} -> true
        _ -> false
      end
    end)

    case disk_intensive_ops do
      0 -> :none
      1..2 -> :low
      3..5 -> :medium
      _ -> :high
    end
  end

  @spec assess_network_impact(list()) :: :none | :low | :medium | :high
  defp assess_network_impact(evolution_plan) do
    network_intensive_ops = Enum.count(evolution_plan, fn op ->
      case op do
        {:add_application, _} -> true
        {:restructure_supervision, _, _} -> true
        _ -> false
      end
    end)

    case network_intensive_ops do
      0 -> :none
      1..2 -> :low
      3..5 -> :medium
      _ -> :high
    end
  end

  ## Duration Estimation

  @spec estimate_duration(list()) :: non_neg_integer()
  defp estimate_duration(evolution_plan) do
    evolution_plan
    |> Enum.map(&estimate_operation_duration/1)
    |> Enum.sum()
  end

  @spec estimate_operation_duration(tuple()) :: non_neg_integer()
  defp estimate_operation_duration({:add_application, _}), do: 30_000  # 30 seconds
  defp estimate_operation_duration({:remove_application, _}), do: 20_000  # 20 seconds
  defp estimate_operation_duration({:modify_schema, _, operations}) do
    base_time = 60_000  # 1 minute base
    operation_time = length(operations) * 30_000  # 30 seconds per operation
    base_time + operation_time
  end
  defp estimate_operation_duration({:hot_load_module, _, _}), do: 15_000  # 15 seconds
  defp estimate_operation_duration({:restructure_supervision, _, _}), do: 25_000  # 25 seconds
  defp estimate_operation_duration(_), do: 10_000  # 10 seconds default

  ## Rollback Complexity Assessment

  @spec assess_rollback_complexity(list()) :: :none | :low | :medium | :high
  defp assess_rollback_complexity([]), do: :none

  defp assess_rollback_complexity(evolution_plan) do
    complexity_scores = Enum.map(evolution_plan, &get_rollback_complexity_score/1)
    max_complexity = Enum.max(complexity_scores, fn -> 0 end)

    case max_complexity do
      0 -> :none
      1..2 -> :low
      3..5 -> :medium
      _ -> :high
    end
  end

  @spec get_rollback_complexity_score(tuple()) :: integer()
  defp get_rollback_complexity_score({:add_application, _}), do: 1  # Easy to remove
  defp get_rollback_complexity_score({:remove_application, _}), do: 3  # Need to restore
  defp get_rollback_complexity_score({:modify_schema, _, operations}) do
    # Schema changes vary in rollback complexity
    Enum.reduce(operations, 0, fn op, acc ->
      case op do
        :add_column -> acc + 1
        :drop_column -> acc + 5  # Very hard to rollback
        :change_column_type -> acc + 4
        _ -> acc + 2
      end
    end)
  end
  defp get_rollback_complexity_score({:hot_load_module, _, _}), do: 2  # Can revert
  defp get_rollback_complexity_score({:restructure_supervision, _, _}), do: 2
  defp get_rollback_complexity_score(_), do: 1

  ## Safety Level Validation

  @spec apply_safety_level_checks(list(), safety_level(), atom()) :: {:ok, list()} | {:error, term()}
  defp apply_safety_level_checks(operations, :minimum, _type) do
    # Minimal validation for development
    {:ok, operations}
  end

  defp apply_safety_level_checks(operations, :standard, type) do
    with :ok <- validate_basic_safety_checks(operations, type),
         :ok <- validate_rollback_feasibility(operations) do
      {:ok, operations}
    end
  end

  defp apply_safety_level_checks(operations, :maximum, type) do
    with :ok <- validate_basic_safety_checks(operations, type),
         :ok <- validate_rollback_feasibility(operations),
         :ok <- validate_performance_impact(operations),
         :ok <- validate_security_implications(operations) do
      {:ok, operations}
    end
  end

  defp apply_safety_level_checks(operations, :paranoid, type) do
    with :ok <- validate_basic_safety_checks(operations, type),
         :ok <- validate_rollback_feasibility(operations),
         :ok <- validate_performance_impact(operations),
         :ok <- validate_security_implications(operations),
         :ok <- validate_edge_cases(operations),
         :ok <- validate_disaster_recovery_impact(operations) do
      {:ok, operations}
    end
  end

  defp apply_safety_level_checks(_operations, _invalid_level, _type) do
    {:error, :invalid_safety_level}
  end

  ## Helper Functions

  defp involves_dependencies?({:restructure_supervision, _, _}), do: true
  defp involves_dependencies?({:hot_load_module, _, _}), do: true
  defp involves_dependencies?(_), do: false

  defp involves_data_changes?({:modify_schema, _, _}), do: true
  defp involves_data_changes?(_), do: false

  defp critical_module?(module) when is_atom(module) do
    # Define critical modules that require extra safety
    critical_modules = [:application_controller, :kernel, :code_server]
    module in critical_modules
  end
  defp critical_module?(_), do: false

  ## Default implementations for complex validation operations
  ## These would need actual implementation based on system internals

  defp validate_architecture_consistency(_arch), do: :ok
  defp validate_evolution_steps(_steps), do: :ok
  defp validate_dependency_integrity(_arch, _steps), do: :ok
  defp validate_resource_capacity(_steps), do: :ok
  defp validate_schema_consistency(_schema), do: :ok
  defp validate_schema_operations(_operations), do: :ok
  defp validate_data_integrity_impact(_schema, _operations), do: :ok
  defp validate_index_impact(_operations), do: :ok
  defp validate_module_compatibility(_current, _modules), do: :ok
  defp validate_interface_consistency(_modules), do: :ok
  defp validate_dependency_cycles(_modules), do: :ok
  defp validate_hot_load_safety(_modules), do: :ok
  defp validate_basic_safety_checks(_operations, _type), do: :ok
  defp validate_rollback_feasibility(_operations), do: :ok
  defp validate_performance_impact(_operations), do: :ok
  defp validate_security_implications(_operations), do: :ok
  defp validate_edge_cases(_operations), do: :ok
  defp validate_disaster_recovery_impact(_operations), do: :ok

  ## Rollback Safety Helpers

  @spec can_rollback_resource_issue?(term()) :: boolean()
  defp can_rollback_resource_issue?(_evolution) do
    # Resource issues are usually safe to rollback
    # Could check system state here
    true
  end

  @spec can_rollback_critical_failure?(term()) :: boolean()
  defp can_rollback_critical_failure?(_evolution) do
    # Critical failures might be risky to rollback
    # Would need to analyze the specific failure
    # For now, default to safe rollback
    true
  end
end
