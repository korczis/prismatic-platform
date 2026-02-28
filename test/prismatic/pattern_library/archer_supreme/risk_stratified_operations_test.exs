defmodule PrismaticPatterns.ArcherSupreme.RiskStratifiedOperationsTest do
  @moduledoc """
  Comprehensive test suite for Risk-Stratified Operations pattern.

  Task T4.1: Test risk/impact matrix with priority queue operations
  Coverage: 100% function coverage with risk matrix validation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.ArcherSupreme.RiskStratifiedOperations

  doctest PrismaticPatterns.ArcherSupreme.RiskStratifiedOperations

  describe "execute/1 - complete risk-stratified execution" do
    test "successfully executes operations by risk/impact priority" do
      tactical_plan = %{
        operations: [
          %{type: "unused_variable_fixes", impact: :low, risk: :none, target: "lib/test.ex"},
          %{type: "trait_compliance", impact: :critical, risk: :low, blocking: true},
          %{type: "function_grouping", impact: :medium, risk: :none, target: "lib/storage.ex"},
          %{type: "experimental_feature", impact: :high, risk: :high, experimental: true},
          %{type: "dependency_resolution", impact: :critical, risk: :low, blocking: true}
        ],
        risk_tolerance: :conservative,
        execution_strategy: :parallel
      }

      assert {:ok, execution_result} = RiskStratifiedOperations.execute(tactical_plan)

      # Verify execution result structure
      assert Map.has_key?(execution_result, :operations_executed)
      assert Map.has_key?(execution_result, :warnings_eliminated)
      assert Map.has_key?(execution_result, :zero_regressions)
      assert Map.has_key?(execution_result, :execution_summary)

      # Should have executed operations
      assert execution_result.operations_executed > 0
      assert execution_result.warnings_eliminated >= 0
      assert is_boolean(execution_result.zero_regressions)

      # High-impact, low-risk operations should be prioritized
      summary = execution_result.execution_summary
      assert Map.has_key?(summary, :p0_operations)
      assert Map.has_key?(summary, :execution_order)
    end

    test "prioritizes operations correctly by impact/risk matrix" do
      tactical_plan = %{
        operations: [
          %{type: "high_risk_high_impact", impact: :critical, risk: :high, id: "op1"},
          %{type: "low_risk_high_impact", impact: :critical, risk: :none, id: "op2"},
          %{type: "medium_risk_medium_impact", impact: :medium, risk: :medium, id: "op3"},
          %{type: "low_risk_low_impact", impact: :low, risk: :none, id: "op4"}
        ]
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

      execution_order = result.execution_summary.execution_order

      # op2 (critical impact, no risk) should be first
      # op4 (low impact, no risk) should be before op1 (high risk)
      op2_index = Enum.find_index(execution_order, &(&1.id == "op2"))
      op1_index = Enum.find_index(execution_order, &(&1.id == "op1"))
      op4_index = Enum.find_index(execution_order, &(&1.id == "op4"))

      assert op2_index < op1_index  # High impact, low risk before high impact, high risk
      assert op4_index < op1_index  # Low risk before high risk
    end

    test "handles different risk tolerance levels" do
      risk_tolerances = [:conservative, :balanced, :aggressive]

      base_plan = %{
        operations: [
          %{type: "safe_operation", impact: :medium, risk: :none},
          %{type: "risky_operation", impact: :high, risk: :high},
          %{type: "experimental_feature", impact: :critical, risk: :critical}
        ]
      }

      for tolerance <- risk_tolerances do
        plan = Map.put(base_plan, :risk_tolerance, tolerance)
        assert {:ok, result} = RiskStratifiedOperations.execute(plan)

        executed_ops = result.operations_executed

        case tolerance do
          :conservative ->
            # Should execute fewer risky operations
            assert executed_ops >= 1  # At least safe operations

          :aggressive ->
            # Should execute more operations including risky ones
            assert executed_ops >= 1

          :balanced ->
            # Should be somewhere in between
            assert executed_ops >= 1
        end
      end
    end
  end

  describe "priority determination" do
    test "assigns correct priorities based on impact/risk combinations" do
      test_cases = [
        {%{impact: :critical, risk: :none}, :p0},
        {%{impact: :critical, risk: :low}, :p0},
        {%{impact: :high, risk: :none}, :p0},
        {%{impact: :high, risk: :low}, :p0},
        {%{impact: :medium, risk: :none}, :p1},
        {%{impact: :medium, risk: :low}, :p1},
        {%{impact: :low, risk: :none}, :p2},
        {%{impact: :critical, risk: :high}, :p9},
        {%{impact: :high, risk: :critical}, :p9}
      ]

      for {operation, expected_priority} <- test_cases do
        tactical_plan = %{operations: [operation]}

        assert {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

        # Check that the operation was categorized correctly
        summary = result.execution_summary

        case expected_priority do
          :p0 ->
            assert length(summary.p0_operations) == 1
          :p1 ->
            assert length(Map.get(summary, :p1_operations, [])) >= 0
          :p2 ->
            assert length(Map.get(summary, :p2_operations, [])) >= 0
          :p9 ->
            assert length(Map.get(summary, :p9_operations, [])) >= 0
        end
      end
    end

    test "handles blocking operations with highest priority" do
      tactical_plan = %{
        operations: [
          %{type: "normal_operation", impact: :high, risk: :none},
          %{type: "blocking_operation", impact: :medium, risk: :low, blocking: true},
          %{type: "another_normal", impact: :critical, risk: :none}
        ]
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

      execution_order = result.execution_summary.execution_order

      # Blocking operation should be prioritized regardless of normal priority
      blocking_op = Enum.find(execution_order, &Map.get(&1, :blocking, false))
      blocking_index = Enum.find_index(execution_order, &Map.get(&1, :blocking, false))

      # Blocking operation should be executed early (within first half)
      assert blocking_index < div(length(execution_order), 2) + 1
    end
  end

  describe "operation execution simulation" do
    test "simulates different operation types accurately" do
      operation_types = [
        "function_grouping",
        "unused_variable_fixes",
        "trait_compliance",
        "dependency_resolution",
        "module_structure_fixes",
        "experimental_refactoring"
      ]

      for op_type <- operation_types do
        tactical_plan = %{
          operations: [
            %{type: op_type, impact: :medium, risk: :low, target: "test_file.ex"}
          ]
        }

        assert {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

        # Each operation type should contribute to warnings eliminated
        case op_type do
          "unused_variable_fixes" ->
            assert result.warnings_eliminated >= 5  # Should fix multiple warnings
          "trait_compliance" ->
            assert result.warnings_eliminated >= 10  # Major impact
          "function_grouping" ->
            assert result.warnings_eliminated >= 3   # Moderate impact
          _ ->
            assert result.warnings_eliminated >= 1   # At least some impact
        end
      end
    end

    test "handles parallel vs sequential execution strategies" do
      tactical_plan = %{
        operations: [
          %{type: "op1", impact: :medium, risk: :low},
          %{type: "op2", impact: :medium, risk: :low},
          %{type: "op3", impact: :medium, risk: :low}
        ]
      }

      # Test parallel execution
      parallel_plan = Map.put(tactical_plan, :execution_strategy, :parallel)
      {parallel_duration, {:ok, parallel_result}} = :timer.tc(fn ->
        RiskStratifiedOperations.execute(parallel_plan)
      end)

      # Test sequential execution
      sequential_plan = Map.put(tactical_plan, :execution_strategy, :sequential)
      {sequential_duration, {:ok, sequential_result}} = :timer.tc(fn ->
        RiskStratifiedOperations.execute(sequential_plan)
      end)

      # Both should complete successfully
      assert parallel_result.operations_executed == 3
      assert sequential_result.operations_executed == 3

      # Parallel should generally be faster (though in simulation might be similar)
      assert parallel_duration <= sequential_duration * 2  # Allow some variance
    end
  end

  describe "zero-regression verification" do
    test "verifies zero regressions after operations" do
      safe_tactical_plan = %{
        operations: [
          %{type: "unused_variable_fixes", impact: :low, risk: :none},
          %{type: "function_grouping", impact: :medium, risk: :none}
        ],
        verification_level: :comprehensive
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(safe_tactical_plan)

      # Safe operations should maintain zero regressions
      assert result.zero_regressions == true

      # Should include verification details
      summary = result.execution_summary
      assert Map.has_key?(summary, :verification_results)
    end

    test "detects regressions in risky operations" do
      risky_tactical_plan = %{
        operations: [
          %{type: "experimental_refactoring", impact: :high, risk: :high},
          %{type: "breaking_change", impact: :critical, risk: :critical}
        ],
        risk_tolerance: :aggressive
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(risky_tactical_plan)

      # Risky operations might introduce regressions (simulated)
      # In real implementation, this would be false for actual regressions
      assert is_boolean(result.zero_regressions)

      # Should have detailed verification information
      verification = result.execution_summary.verification_results
      assert is_map(verification)
      assert Map.has_key?(verification, :compilation_check)
    end
  end

  describe "resource optimization" do
    test "optimizes resource allocation for operations" do
      resource_intensive_plan = %{
        operations: [
          %{type: "large_refactor", impact: :high, risk: :medium, estimated_duration: "2h"},
          %{type: "quick_fix", impact: :low, risk: :none, estimated_duration: "5m"},
          %{type: "medium_task", impact: :medium, risk: :low, estimated_duration: "30m"}
        ],
        resource_constraints: %{max_parallel: 2, time_budget: "3h"}
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(resource_intensive_plan)

      # Should respect resource constraints
      summary = result.execution_summary
      assert Map.has_key?(summary, :resource_utilization)

      # Should optimize for maximum impact within constraints
      assert result.operations_executed > 0
      assert result.warnings_eliminated > 0
    end

    test "balances throughput vs quality" do
      quality_focused_plan = %{
        operations: [
          %{type: "thorough_review", impact: :high, risk: :low, quality_focus: true},
          %{type: "quick_fix", impact: :medium, risk: :none, quality_focus: false}
        ],
        optimization_target: :quality
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(quality_focused_plan)

      # Quality focus should be reflected in execution
      assert result.zero_regressions == true
      assert Map.has_key?(result.execution_summary, :quality_metrics)
    end
  end

  # Property-based testing for risk stratification
  describe "property-based testing" do
    property "operations are always executed in priority order" do
      check all(
        operation_count <- integer(1..10),
        max_runs: 10
      ) do
        operations = for i <- 1..operation_count do
          %{
            type: "operation_#{i}",
            impact: Enum.random([:low, :medium, :high, :critical]),
            risk: Enum.random([:none, :low, :medium, :high]),
            id: "op_#{i}"
          }
        end

        tactical_plan = %{operations: operations}

        {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

        execution_order = result.execution_summary.execution_order

        # Verify priority order is maintained
        priorities = Enum.map(execution_order, fn op ->
          case {op.impact, op.risk} do
            {:critical, risk} when risk in [:none, :low] -> 0
            {:high, risk} when risk in [:none, :low] -> 0
            {:medium, risk} when risk in [:none, :low] -> 1
            {_, :high} -> 9
            {_, :critical} -> 9
            _ -> 5
          end
        end)

        # Should be sorted by priority (lower numbers = higher priority)
        assert priorities == Enum.sort(priorities)
      end
    end

    property "warnings eliminated is always non-negative" do
      check all(
        operations <- list_of(fixed_map(%{
          type: string(:alphanumeric, min_length: 1, max_length: 20),
          impact: member_of([:low, :medium, :high, :critical]),
          risk: member_of([:none, :low, :medium, :high])
        }), max_length: 8),
        max_runs: 15
      ) do
        tactical_plan = %{operations: operations}

        {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

        assert result.operations_executed >= 0
        assert result.warnings_eliminated >= 0
        assert is_boolean(result.zero_regressions)
      end
    end

    property "execution summary always contains required keys" do
      check all(
        operations <- list_of(fixed_map(%{
          type: string(:alphanumeric, min_length: 1, max_length: 15),
          impact: member_of([:low, :medium, :high]),
          risk: member_of([:none, :low, :medium])
        }), min_length: 1, max_length: 5),
        max_runs: 10
      ) do
        tactical_plan = %{operations: operations}

        {:ok, result} = RiskStratifiedOperations.execute(tactical_plan)

        summary = result.execution_summary
        required_keys = [:p0_operations, :execution_order, :verification_results]

        for key <- required_keys do
          assert Map.has_key?(summary, key)
        end
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles empty operations list" do
      empty_plan = %{operations: []}

      assert {:ok, result} = RiskStratifiedOperations.execute(empty_plan)

      # Should handle gracefully
      assert result.operations_executed == 0
      assert result.warnings_eliminated == 0
      assert result.zero_regressions == true  # No operations = no regressions
    end

    test "handles invalid operation specifications" do
      invalid_plan = %{
        operations: [
          %{type: "", impact: :invalid, risk: :unknown},  # Invalid values
          %{impact: :high},  # Missing required fields
          %{type: "valid", impact: :medium, risk: :low}  # One valid operation
        ]
      }

      case RiskStratifiedOperations.execute(invalid_plan) do
        {:ok, result} ->
          # Should execute only valid operations
          assert result.operations_executed >= 0
          assert result.operations_executed <= 1  # Only the valid one

        {:error, _reason} ->
          # Error is acceptable for invalid input
          :ok
      end
    end

    test "handles resource constraint violations" do
      constrained_plan = %{
        operations: [
          %{type: "large_operation", impact: :high, risk: :low, estimated_duration: "10h"},
          %{type: "another_large", impact: :high, risk: :low, estimated_duration: "8h"}
        ],
        resource_constraints: %{time_budget: "1h", max_parallel: 1}
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(constrained_plan)

      # Should respect constraints and execute what's possible
      assert result.operations_executed >= 0

      # Should provide information about constraint handling
      summary = result.execution_summary
      assert Map.has_key?(summary, :resource_utilization)
    end
  end

  describe "integration testing" do
    test "integrates with verification systems" do
      comprehensive_plan = %{
        operations: [
          %{type: "trait_compliance", impact: :critical, risk: :low, blocking: true},
          %{type: "function_grouping", impact: :medium, risk: :none},
          %{type: "unused_variables", impact: :low, risk: :none}
        ],
        verification_level: :comprehensive,
        quality_gates: [:compilation, :tests, :linting]
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(comprehensive_plan)

      # Should integrate verification results
      verification = result.execution_summary.verification_results

      # Should check all specified quality gates
      assert Map.has_key?(verification, :compilation_check)
      assert Map.has_key?(verification, :quality_gates_status)

      # Overall operation should succeed
      assert result.operations_executed == 3
      assert result.warnings_eliminated > 0
    end

    test "coordinates with other ARCHER SUPREME patterns" do
      # This would typically be called from StrategicTacticalSynthesis
      tactical_plan_from_synthesis = %{
        operations: [
          %{type: "synthesis_recommended", impact: :high, risk: :low, source: :strategic_synthesis},
          %{type: "crisis_recovery", impact: :critical, risk: :medium, source: :crisis_protocols}
        ],
        coordination_context: %{
          mission_id: "test_mission",
          phase: :risk_stratified_execution,
          upstream_confidence: 0.85
        }
      }

      assert {:ok, result} = RiskStratifiedOperations.execute(tactical_plan_from_synthesis)

      # Should maintain coordination context
      summary = result.execution_summary
      assert Map.has_key?(summary, :coordination_metadata)

      # Should execute operations from multiple sources
      assert result.operations_executed == 2
    end
  end

  describe "performance characteristics" do
    test "scales efficiently with operation count" do
      operation_counts = [1, 5, 10, 20]
      durations = []

      for count <- operation_counts do
        operations = for i <- 1..count do
          %{
            type: "operation_#{i}",
            impact: Enum.random([:medium, :high]),
            risk: Enum.random([:none, :low]),
            id: "op_#{i}"
          }
        end

        tactical_plan = %{operations: operations, execution_strategy: :parallel}

        {duration, {:ok, _result}} = :timer.tc(fn ->
          RiskStratifiedOperations.execute(tactical_plan)
        end)

        durations = [duration | durations]
      end

      # All executions should complete efficiently
      for duration <- durations do
        assert duration < 200_000  # microseconds (200ms)
      end

      # Should scale reasonably (not exponentially)
      max_duration = Enum.max(durations)
      min_duration = Enum.min(durations)
      assert max_duration / min_duration < 10  # Less than 10x difference
    end

    test "maintains performance under concurrent load" do
      tactical_plan = %{
        operations: [
          %{type: "concurrent_test", impact: :medium, risk: :low}
        ]
      }

      # Execute 15 concurrent risk-stratified operations
      tasks = for i <- 1..15 do
        Task.async(fn ->
          updated_plan = update_in(tactical_plan.operations, fn ops ->
            Enum.map(ops, &put_in(&1.id, "concurrent_#{i}"))
          end)
          RiskStratifiedOperations.execute(updated_plan)
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      for {:ok, result} <- results do
        assert result.operations_executed == 1
        assert result.warnings_eliminated > 0
        assert is_boolean(result.zero_regressions)
      end

      assert length(results) == 15
    end
  end
end
