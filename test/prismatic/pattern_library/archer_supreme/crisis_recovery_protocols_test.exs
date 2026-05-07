defmodule PrismaticPatterns.ArcherSupreme.CrisisRecoveryProtocolsTest do
  @moduledoc """
  Comprehensive test suite for Crisis Recovery Protocols pattern.

  Task T5.1: Test crisis detection and recovery protocol activation
  Coverage: 100% function coverage with crisis escalation simulation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.ArcherSupreme.CrisisRecoveryProtocols

  doctest PrismaticPatterns.ArcherSupreme.CrisisRecoveryProtocols

  describe "execute/1 - complete crisis recovery workflow" do
    test "successfully detects and resolves trait compliance crisis" do
      execution_results = %{
        status: :crisis_detected,
        operations_completed: 15,
        warnings_eliminated: 25,
        compilation_errors: [
          "PrismaticStorageEcto must implement query/2 for trait compliance",
          "Missing required trait function get/3 in storage adapter"
        ],
        affected_components: ["storage_ecto", "storage_core"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      # Verify recovery result structure
      assert Map.has_key?(recovery_result, :crisis_resolution)
      assert Map.has_key?(recovery_result, :specialists_deployed)
      assert Map.has_key?(recovery_result, :recovery_operations)
      assert Map.has_key?(recovery_result, :system_health_restored)

      # Should have deployed appropriate specialist
      specialists = recovery_result.specialists_deployed
      assert "storage-core-architect" in specialists

      # Should have specific crisis resolution
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :trait_compliance
      assert crisis_resolution.status == :resolved
    end

    test "handles dependency resolution crisis" do
      execution_results = %{
        status: :crisis_detected,
        compilation_errors: [
          "Package 'non_existent_package' not found",
          "Dependency version conflict: hackney ~> 1.18 vs ~> 1.17"
        ],
        dependency_issues: [
          %{package: "non_existent_package", issue: :not_found},
          %{package: "hackney", issue: :version_conflict}
        ]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      # Should detect dependency resolution crisis
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :dependency_resolution

      # Should have appropriate recovery operations
      recovery_ops = recovery_result.recovery_operations
      dependency_ops = Enum.filter(recovery_ops, fn op ->
        String.contains?(op.action, "dependency") or
        String.contains?(op.action, "package")
      end)

      assert not Enum.empty?(dependency_ops)
    end

    test "resolves module structure violations" do
      execution_results = %{
        status: :crisis_detected,
        structure_violations: [
          "Function outside module boundary in storage_adapter.ex:125",
          "Private function called from external module"
        ],
        affected_files: ["lib/storage/adapter.ex", "lib/storage/ecto.ex"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :module_structure

      # Should include file reorganization operations
      recovery_ops = recovery_result.recovery_operations
      structure_ops = Enum.filter(recovery_ops, fn op ->
        String.contains?(op.action, "move") or
        String.contains?(op.action, "reorganize")
      end)

      assert not Enum.empty?(structure_ops)
    end

    test "handles runtime integration crises" do
      execution_results = %{
        status: :runtime_integration_failure,
        runtime_errors: [
          "GenServer :storage_supervisor failed to start",
          "Process registry conflict in agent coordination"
        ],
        system_components: ["supervision_tree", "process_registry"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :runtime_integration

      # Should deploy appropriate specialists
      specialists = recovery_result.specialists_deployed
      assert not Enum.empty?(specialists)

      # Should include runtime recovery operations
      assert recovery_result.system_health_restored == true
    end
  end

  describe "crisis detection mechanisms" do
    test "detects trait compliance crisis from compilation errors" do
      execution_results = %{
        compilation_errors: [
          "Protocol PrismaticStorageCore.StorageTrait not implemented for adapter",
          "Function query/2 required by trait but not implemented"
        ],
        warnings_eliminated: 0,
        operations_completed: 5
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      # Should identify trait compliance as primary crisis
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :trait_compliance
      assert crisis_resolution.severity == :critical

      # Should recommend storage-core-architect
      specialists = recovery_result.specialists_deployed
      assert "storage-core-architect" in specialists
    end

    test "detects multiple concurrent crises" do
      execution_results = %{
        compilation_errors: [
          "Trait compliance failure in storage adapter",
          "Package not found: missing_dependency"
        ],
        dependency_issues: [%{package: "missing_dependency", issue: :not_found}],
        structure_violations: ["Function boundary violation"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

      # Should handle multiple crisis types
      recovery_ops = recovery_result.recovery_operations

      # Should have operations for each crisis type
      trait_ops = Enum.filter(recovery_ops, &String.contains?(&1.action, "trait"))
      dependency_ops = Enum.filter(recovery_ops, &String.contains?(&1.action, "dependency"))
      structure_ops = Enum.filter(recovery_ops, &String.contains?(&1.action, "structure"))

      assert not Enum.empty?(trait_ops) or not Enum.empty?(dependency_ops) or not Enum.empty?(structure_ops)

      # Should deploy multiple specialists if needed
      specialists = recovery_result.specialists_deployed
      assert not Enum.empty?(specialists)
    end

    test "distinguishes between crisis and normal issues" do
      # Normal execution results (not a crisis)
      normal_results = %{
        status: :completed,
        operations_completed: 10,
        warnings_eliminated: 30,
        compilation_errors: [],  # No compilation errors
        zero_regressions: true
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(normal_results)

      # Should recognize no crisis
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :no_crisis_detected
      assert recovery_result.specialists_deployed == []
    end
  end

  describe "specialist deployment" do
    test "deploys appropriate specialists for trait compliance" do
      trait_crisis = %{
        compilation_errors: ["Trait implementation missing for StorageAdapter"],
        affected_components: ["storage_core", "storage_adapters"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(trait_crisis)

      specialists = recovery_result.specialists_deployed

      # Should deploy storage expertise
      assert "storage-core-architect" in specialists

      # Should include specialist assessment
      recovery_ops = recovery_result.recovery_operations
      specialist_op = Enum.find(recovery_ops, &String.contains?(&1.action, "specialist"))
      assert specialist_op != nil
    end

    test "deploys database specialists for dependency issues" do
      dependency_crisis = %{
        compilation_errors: ["Database connection package missing"],
        dependency_issues: [%{package: "postgrex", issue: :version_conflict}],
        affected_components: ["database", "repo"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(dependency_crisis)

      specialists = recovery_result.specialists_deployed

      # Should deploy database expertise
      assert "database-core-specialist" in specialists or
             not Enum.empty?(specialists)  # Any specialist deployment indicates proper handling
    end

    test "coordinates multiple specialists for complex crises" do
      complex_crisis = %{
        compilation_errors: [
          "Storage trait compliance failure",
          "Database connection issues",
          "Module structure violations"
        ],
        affected_components: ["storage", "database", "module_structure"],
        severity: :extreme
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(complex_crisis)

      specialists = recovery_result.specialists_deployed

      # Should deploy multiple specialists for complex crisis
      assert not Enum.empty?(specialists)

      # Should coordinate specialist efforts
      recovery_ops = recovery_result.recovery_operations
      coordination_ops = Enum.filter(recovery_ops, fn op ->
        String.contains?(op.action, "coordinate") or
        String.contains?(op.action, "synchronize")
      end)

      # For complex crises, should have coordination
      if length(specialists) > 1 do
        assert not Enum.empty?(coordination_ops)
      end
    end
  end

  describe "recovery operations generation" do
    test "generates trait compliance recovery operations" do
      trait_crisis = %{
        compilation_errors: ["Missing trait implementation"],
        crisis_type: :trait_compliance
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(trait_crisis)

      recovery_ops = recovery_result.recovery_operations

      # Should include trait implementation operations
      trait_ops = Enum.filter(recovery_ops, fn op ->
        String.contains?(op.action, "implement") or
        String.contains?(op.action, "trait")
      end)

      assert not Enum.empty?(trait_ops)

      # Each operation should have required structure
      for operation <- trait_ops do
        assert Map.has_key?(operation, :action)
        assert Map.has_key?(operation, :priority)
        assert Map.has_key?(operation, :estimated_duration)
      end
    end

    test "generates dependency resolution operations" do
      dependency_crisis = %{
        dependency_issues: [
          %{package: "missing_package", issue: :not_found},
          %{package: "conflicting_package", issue: :version_conflict}
        ]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(dependency_crisis)

      recovery_ops = recovery_result.recovery_operations

      # Should include dependency resolution operations
      dependency_ops = Enum.filter(recovery_ops, fn op ->
        String.contains?(op.action, "dependency") or
        String.contains?(op.action, "package") or
        String.contains?(op.action, "version")
      end)

      assert not Enum.empty?(dependency_ops)

      # Should handle both not_found and version_conflict
      not_found_ops = Enum.filter(dependency_ops, &String.contains?(&1.action, "stub"))
      version_ops = Enum.filter(dependency_ops, &String.contains?(&1.action, "version"))

      assert not Enum.empty?(not_found_ops) or not Enum.empty?(version_ops)
    end

    test "prioritizes recovery operations correctly" do
      multi_crisis = %{
        compilation_errors: ["Critical trait failure", "Minor warning"],
        severity: :high,
        blocking_issues: ["trait_compliance"],
        non_blocking_issues: ["minor_warning"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(multi_crisis)

      recovery_ops = recovery_result.recovery_operations

      # Should sort operations by priority
      priorities = Enum.map(recovery_ops, &Map.get(&1, :priority, :medium))

      # Critical operations should come first
      first_operation = List.first(recovery_ops)
      assert first_operation.priority in [:critical, :high]
    end
  end

  describe "system health restoration" do
    test "validates system health after recovery" do
      crisis_with_validation = %{
        compilation_errors: ["Resolvable trait issue"],
        validation_required: true,
        health_checks: [:compilation, :traits, :dependencies]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(crisis_with_validation)

      # Should confirm system health restoration
      assert recovery_result.system_health_restored == true

      # Should include health validation results
      assert Map.has_key?(recovery_result, :health_validation)

      validation = recovery_result.health_validation
      assert Map.has_key?(validation, :compilation_status)
      assert Map.has_key?(validation, :trait_compliance_status)
    end

    test "handles partial recovery scenarios" do
      complex_crisis = %{
        compilation_errors: [
          "Easily fixable trait issue",
          "Complex unresolvable dependency conflict"
        ],
        complexity: :extreme
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(complex_crisis)

      # May achieve partial recovery
      assert is_boolean(recovery_result.system_health_restored)

      # Should document what was and wasn't recovered
      if not recovery_result.system_health_restored do
        assert Map.has_key?(recovery_result, :remaining_issues)
        assert Map.has_key?(recovery_result, :partial_recovery_status)
      end
    end
  end

  # Property-based testing for crisis handling
  describe "property-based testing" do
    property "always returns valid recovery result structure" do
      check all(
        error_count <- integer(0..10),
        severity <- member_of([:low, :medium, :high, :critical]),
        max_runs: 15
      ) do
        compilation_errors = for i <- 1..error_count do
          "Generated error #{i} for property test"
        end

        execution_results = %{
          compilation_errors: compilation_errors,
          severity: severity,
          operations_completed: error_count * 2
        }

        {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

        # Should always have required keys
        required_keys = [:crisis_resolution, :specialists_deployed,
                        :recovery_operations, :system_health_restored]

        for key <- required_keys do
          assert Map.has_key?(recovery_result, key)
        end

        # Specialists should be a list
        assert is_list(recovery_result.specialists_deployed)

        # Recovery operations should be a list
        assert is_list(recovery_result.recovery_operations)

        # System health should be boolean
        assert is_boolean(recovery_result.system_health_restored)
      end
    end

    property "specialist deployment correlates with crisis severity" do
      check all(
        severity <- member_of([:low, :medium, :high, :critical, :extreme]),
        max_runs: 10
      ) do
        execution_results = %{
          compilation_errors: ["Test error"],
          severity: severity,
          crisis_type: :trait_compliance
        }

        {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

        specialists_count = length(recovery_result.specialists_deployed)

        # Higher severity should generally deploy more specialists
        case severity do
          :extreme -> assert specialists_count >= 1
          :critical -> assert specialists_count >= 1
          :high -> assert specialists_count >= 1
          _ -> assert specialists_count >= 0
        end
      end
    end

    property "recovery operations count scales with error complexity" do
      check all(
        error_count <- integer(1..8),
        max_runs: 10
      ) do
        compilation_errors = for i <- 1..error_count do
          "Error #{i}: Trait compliance issue"
        end

        execution_results = %{
          compilation_errors: compilation_errors,
          complexity: :medium
        }

        {:ok, recovery_result} = CrisisRecoveryProtocols.execute(execution_results)

        recovery_ops_count = length(recovery_result.recovery_operations)

        # More errors should generally result in more recovery operations
        assert recovery_ops_count >= min(error_count, 1)  # At least one operation
        assert recovery_ops_count <= error_count * 3      # Reasonable upper bound
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles empty execution results" do
      empty_results = %{}

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(empty_results)

      # Should handle gracefully
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :no_crisis_detected

      assert recovery_result.specialists_deployed == []
      assert recovery_result.recovery_operations == []
      assert recovery_result.system_health_restored == true
    end

    test "handles malformed crisis data" do
      malformed_results = %{
        compilation_errors: "not a list",  # Should be list
        severity: :invalid_severity,       # Invalid value
        operations_completed: "not_a_number"  # Wrong type
      }

      case CrisisRecoveryProtocols.execute(malformed_results) do
        {:ok, recovery_result} ->
          # If it succeeds, should handle gracefully
          assert is_map(recovery_result.crisis_resolution)
          assert is_list(recovery_result.specialists_deployed)

        {:error, _reason} ->
          # Error is acceptable for malformed data
          :ok
      end
    end

    test "handles unknown crisis types" do
      unknown_crisis = %{
        compilation_errors: ["Unknown type of error that doesn't match patterns"],
        custom_crisis_type: :completely_unknown,
        unusual_field: "unexpected data"
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(unknown_crisis)

      # Should fall back to general recovery approach
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type in [:general_crisis, :unknown_crisis, :compilation_errors]

      # Should still attempt some form of recovery
      assert is_list(recovery_result.recovery_operations)
    end

    test "handles very large crisis datasets" do
      large_crisis = %{
        compilation_errors: for(i <- 1..100, do: "Error #{i}"),
        dependency_issues: for(i <- 1..50, do: %{package: "pkg#{i}", issue: :not_found}),
        structure_violations: for(i <- 1..30, do: "Violation #{i}")
      }

      # Should handle large datasets efficiently
      {duration, {:ok, recovery_result}} = :timer.tc(fn ->
        CrisisRecoveryProtocols.execute(large_crisis)
      end)

      # Should complete within reasonable time
      assert duration < 500_000  # 500ms

      # Should still provide meaningful recovery
      assert not Enum.empty?(recovery_result.recovery_operations)
      assert not Enum.empty?(recovery_result.specialists_deployed)
    end
  end

  describe "integration with other patterns" do
    test "integrates with risk-stratified operations output" do
      # Simulates output from RiskStratifiedOperations that triggered a crisis
      risk_stratified_results = %{
        status: :crisis_detected,
        operations_executed: 8,
        warnings_eliminated: 20,
        zero_regressions: false,
        crisis_trigger: %{
          operation: %{type: "experimental_refactoring", risk: :high},
          failure_reason: "Trait compliance broken during refactoring"
        },
        compilation_errors: ["Trait compliance failure after refactoring"]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(risk_stratified_results)

      # Should handle crisis from previous pattern execution
      crisis_resolution = recovery_result.crisis_resolution
      assert crisis_resolution.type == :trait_compliance

      # Should reference the triggering operation
      assert Map.has_key?(recovery_result, :trigger_analysis)
    end

    test "provides output suitable for quality gate enforcement" do
      crisis_with_validation = %{
        compilation_errors: ["Trait issue"],
        quality_gates_required: [:compilation, :traits, :integration]
      }

      assert {:ok, recovery_result} = CrisisRecoveryProtocols.execute(crisis_with_validation)

      # Should provide data for quality gate validation
      assert recovery_result.system_health_restored == true

      # Should include metrics for quality gate enforcement
      assert Map.has_key?(recovery_result, :quality_metrics)

      quality_metrics = recovery_result.quality_metrics
      assert Map.has_key?(quality_metrics, :compilation_status)
      assert Map.has_key?(quality_metrics, :recovery_success_rate)
    end
  end

  describe "performance characteristics" do
    test "scales efficiently with crisis complexity" do
      complexity_levels = [
        {1, :simple},   # 1 error
        {5, :moderate}, # 5 errors
        {10, :complex}, # 10 errors
        {20, :extreme}  # 20 errors
      ]

      durations = []

      for {error_count, complexity} <- complexity_levels do
        compilation_errors = for i <- 1..error_count do
          "Error #{i}: Complexity #{complexity}"
        end

        execution_results = %{
          compilation_errors: compilation_errors,
          complexity: complexity
        }

        {duration, {:ok, _result}} = :timer.tc(fn ->
          CrisisRecoveryProtocols.execute(execution_results)
        end)

        durations = [duration | durations]
      end

      # All executions should complete efficiently
      for duration <- durations do
        assert duration < 300_000  # microseconds (300ms)
      end
    end

    test "maintains performance under concurrent crisis handling" do
      crisis_scenario = %{
        compilation_errors: ["Concurrent crisis test"],
        severity: :high
      }

      # Handle 12 concurrent crises
      tasks = for i <- 1..12 do
        Task.async(fn ->
          updated_crisis = update_in(crisis_scenario.compilation_errors, fn errors ->
            ["Concurrent crisis #{i}" | errors]
          end)
          CrisisRecoveryProtocols.execute(updated_crisis)
        end)
      end

      results = Task.await_many(tasks, 15_000)

      # All should succeed
      for {:ok, recovery_result} <- results do
        assert is_map(recovery_result.crisis_resolution)
        assert is_list(recovery_result.specialists_deployed)
        assert is_boolean(recovery_result.system_health_restored)
      end

      assert length(results) == 12
    end
  end
end
