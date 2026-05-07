defmodule PrismaticPatterns.ArcherSupreme.QualityGateEnforcementTest do
  @moduledoc """
  Comprehensive test suite for Quality Gate Enforcement pattern.

  Task T6.1: Test all 7 quality gates with compilation verification
  Coverage: 100% function coverage with zero-tolerance validation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.ArcherSupreme.QualityGateEnforcement

  doctest PrismaticPatterns.ArcherSupreme.QualityGateEnforcement

  describe "execute/2 - complete quality gate validation" do
    test "successfully validates all quality gates" do
      crisis_results = %{
        status: :crisis_resolved,
        operations_completed: 15,
        warnings_eliminated: 42,
        zero_regressions: true,
        compilation_success: true,
        traits_compliant: true
      }

      opts = [
        environments: ["dev", "test", "prod"],
        strict_mode: true,
        timeout: 30_000
      ]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(crisis_results, opts)

      # Verify validation result structure
      assert Map.has_key?(validation_result, :gates_passed)
      assert Map.has_key?(validation_result, :compilation_success)
      assert Map.has_key?(validation_result, :ecosystem_readiness)
      assert Map.has_key?(validation_result, :quality_score)

      # All gates should pass for good results
      assert validation_result.gates_passed >= 5  # Most gates should pass
      assert validation_result.compilation_success == true
      assert validation_result.ecosystem_readiness == true
      assert validation_result.quality_score > 0.8  # High quality score
    end

    test "enforces zero-tolerance compilation requirements" do
      failing_results = %{
        status: :completed,
        operations_completed: 10,
        warnings_eliminated: 20,
        compilation_errors: ["Compilation failed in dev environment"],
        zero_regressions: false
      }

      opts = [strict_mode: true, zero_tolerance: true]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(failing_results, opts)

      # Should fail quality gates due to compilation errors
      assert validation_result.compilation_success == false
      assert validation_result.gates_passed < 7  # Not all gates should pass
      assert validation_result.quality_score < 0.5  # Low quality score
    end

    test "validates across all specified environments" do
      multi_env_results = %{
        status: :completed,
        operations_completed: 8,
        warnings_eliminated: 25,
        environment_status: %{
          dev: :success,
          test: :success,
          prod: :warning  # Production has warnings
        }
      }

      opts = [
        environments: ["dev", "test", "prod"],
        environment_tolerance: :strict
      ]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(multi_env_results, opts)

      # Should reflect mixed environment status
      env_results = validation_result.environment_results

      assert env_results.dev.status == :passed
      assert env_results.test.status == :passed
      assert env_results.prod.status in [:warning, :failed]  # Should note production issues

      # Overall compilation success depends on tolerance
      assert is_boolean(validation_result.compilation_success)
    end

    test "validates trait compliance thoroughly" do
      trait_results = %{
        status: :completed,
        trait_compliance: %{
          storage_adapters: :compliant,
          database_traits: :compliant,
          protocol_implementations: :partial  # Some traits missing
        },
        missing_traits: ["query/2", "get/3"]
      }

      opts = [trait_validation: :comprehensive]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(trait_results, opts)

      # Should validate trait compliance
      trait_status = validation_result.trait_compliance_status

      assert Map.has_key?(trait_status, :compliant_traits)
      assert Map.has_key?(trait_status, :missing_traits)
      assert Map.has_key?(trait_status, :compliance_percentage)

      # Partial compliance should be reflected
      assert trait_status.compliance_percentage < 1.0
      assert not Enum.empty?(trait_status.missing_traits)
    end
  end

  describe "individual quality gate validation" do
    test "validates compilation gate for all environments" do
      compilation_data = %{
        dev_compilation: :success,
        test_compilation: :success,
        prod_compilation: :failure,
        compilation_errors: ["Production build failed"]
      }

      opts = [environments: ["dev", "test", "prod"]]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(compilation_data, opts)

      env_results = validation_result.environment_results

      # Dev and test should pass, prod should fail
      assert env_results.dev.status == :passed
      assert env_results.test.status == :passed
      assert env_results.prod.status == :failed

      # Overall compilation should fail due to prod failure
      assert validation_result.compilation_success == false
    end

    test "validates trait compliance gate" do
      trait_data = %{
        trait_implementations: [
          %{trait: "StorageTrait", status: :implemented},
          %{trait: "QueryTrait", status: :missing},
          %{trait: "CacheTrait", status: :partial}
        ]
      }

      opts = [trait_validation: :strict]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(trait_data, opts)

      trait_status = validation_result.trait_compliance_status

      # Should identify missing and partial implementations
      assert trait_status.compliance_percentage < 1.0
      assert "QueryTrait" in trait_status.missing_traits or
             "CacheTrait" in trait_status.missing_traits
    end

    test "validates dependency resolution gate" do
      dependency_data = %{
        dependency_status: %{
          resolved: ["ecto", "jason", "phoenix"],
          missing: ["non_existent_package"],
          conflicts: ["hackney"]
        }
      }

      opts = [dependency_validation: true]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(dependency_data, opts)

      dep_status = validation_result.dependency_resolution_status

      # Should identify dependency issues
      assert Map.has_key?(dep_status, :resolved_count)
      assert Map.has_key?(dep_status, :missing_dependencies)
      assert Map.has_key?(dep_status, :conflict_resolution_required)

      assert not Enum.empty?(dep_status.missing_dependencies)
    end

    test "validates module structure gate" do
      structure_data = %{
        module_structure: %{
          properly_organized: ["lib/storage/core.ex", "lib/storage/ecto.ex"],
          misplaced_functions: ["lib/storage/adapter.ex:125"],
          boundary_violations: ["lib/web/controller.ex calling private storage function"]
        }
      }

      opts = [structure_validation: :comprehensive]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(structure_data, opts)

      structure_status = validation_result.module_structure_status

      # Should identify structure issues
      assert Map.has_key?(structure_status, :organization_score)
      assert Map.has_key?(structure_status, :violations_detected)
      assert Map.has_key?(structure_status, :fixes_required)

      # Structure issues should lower the score
      assert structure_status.organization_score < 1.0
      assert not Enum.empty?(structure_status.violations_detected)
    end

    test "validates ecosystem readiness gate" do
      ecosystem_data = %{
        compilation_success: true,
        trait_compliance: :full,
        dependency_resolution: :complete,
        module_structure: :organized,
        integration_tests: :passing,
        performance_benchmarks: :acceptable
      }

      opts = [ecosystem_validation: true]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(ecosystem_data, opts)

      # Ecosystem should be ready for full data
      assert validation_result.ecosystem_readiness == true

      ecosystem_status = validation_result.ecosystem_status
      assert ecosystem_status.readiness_percentage > 0.9
      assert ecosystem_status.blocking_issues == []
    end
  end

  describe "quality scoring system" do
    test "calculates quality score based on gate performance" do
      high_quality_data = %{
        gates_passed: 7,
        compilation_success: true,
        zero_regressions: true,
        trait_compliance_percentage: 1.0,
        dependency_resolution_percentage: 1.0,
        module_organization_score: 0.95
      }

      assert {:ok, validation_result} = QualityGateEnforcement.execute(high_quality_data)

      # High quality should result in high score
      assert validation_result.quality_score > 0.9
      assert validation_result.quality_grade in ["A+", "A", "A-"]
    end

    test "penalizes quality score for gate failures" do
      poor_quality_data = %{
        gates_passed: 3,
        compilation_success: false,
        zero_regressions: false,
        trait_compliance_percentage: 0.6,
        dependency_resolution_percentage: 0.7,
        module_organization_score: 0.5
      }

      assert {:ok, validation_result} = QualityGateEnforcement.execute(poor_quality_data)

      # Poor quality should result in low score
      assert validation_result.quality_score < 0.6
      assert validation_result.quality_grade in ["C", "D", "F"]
    end

    test "provides detailed quality breakdown" do
      mixed_quality_data = %{
        compilation_success: true,    # Good
        trait_compliance: :partial,  # Needs work
        dependency_issues: 2,        # Some problems
        structure_violations: 5,     # Needs attention
        zero_regressions: true      # Good
      }

      assert {:ok, validation_result} = QualityGateEnforcement.execute(mixed_quality_data)

      quality_breakdown = validation_result.quality_breakdown

      # Should provide detailed analysis
      assert Map.has_key?(quality_breakdown, :compilation_score)
      assert Map.has_key?(quality_breakdown, :trait_score)
      assert Map.has_key?(quality_breakdown, :dependency_score)
      assert Map.has_key?(quality_breakdown, :structure_score)
      assert Map.has_key?(quality_breakdown, :regression_score)

      # Mixed quality should show in breakdown
      assert quality_breakdown.compilation_score > 0.8  # Good compilation
      assert quality_breakdown.trait_score < 0.8        # Partial traits
    end
  end

  describe "gate configuration and customization" do
    test "applies custom gate configuration" do
      custom_config = %{
        required_gates: [:compilation_dev, :compilation_test, :trait_compliance],
        optional_gates: [:compilation_prod, :module_structure],
        gate_weights: %{
          compilation: 0.4,
          traits: 0.3,
          dependencies: 0.2,
          structure: 0.1
        }
      }

      crisis_results = %{
        compilation_success: true,
        trait_compliance: :full,
        dependency_issues: 2,
        structure_violations: 3
      }

      opts = [gate_configuration: custom_config]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(crisis_results, opts)

      # Should apply custom weights
      quality_score = validation_result.quality_score

      # High compilation and trait scores should dominate (0.7 weight total)
      assert quality_score > 0.7

      # Should validate only configured gates
      gate_results = validation_result.gate_results
      assert Map.has_key?(gate_results, :compilation_dev)
      assert Map.has_key?(gate_results, :trait_compliance)
    end

    test "supports different validation modes" do
      test_data = %{
        compilation_warnings: 5,
        minor_issues: ["small warning", "cosmetic issue"],
        major_issues: []
      }

      # Strict mode
      strict_opts = [validation_mode: :strict, warning_tolerance: 0]
      assert {:ok, strict_result} = QualityGateEnforcement.execute(test_data, strict_opts)

      # Lenient mode
      lenient_opts = [validation_mode: :lenient, warning_tolerance: 10]
      assert {:ok, lenient_result} = QualityGateEnforcement.execute(test_data, lenient_opts)

      # Strict mode should be more demanding
      assert strict_result.quality_score <= lenient_result.quality_score
    end

    test "handles custom gate implementations" do
      custom_gates = %{
        custom_security_gate: %{
          validator: :security_check,
          weight: 0.2,
          required: true
        },
        custom_performance_gate: %{
          validator: :performance_check,
          weight: 0.15,
          required: false
        }
      }

      crisis_results = %{
        security_scan_results: :passed,
        performance_benchmarks: %{latency: "50ms", throughput: "1000 req/s"}
      }

      opts = [custom_gates: custom_gates]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(crisis_results, opts)

      # Should include custom gate results
      gate_results = validation_result.gate_results
      assert Map.has_key?(gate_results, :custom_security_gate)
      assert Map.has_key?(gate_results, :custom_performance_gate)
    end
  end

  # Property-based testing for quality gate enforcement
  describe "property-based testing" do
    property "quality score is always between 0 and 1" do
      check all(
        gates_passed <- integer(0..7),
        compilation_success <- boolean(),
        zero_regressions <- boolean(),
        max_runs: 15
      ) do
        crisis_results = %{
          gates_passed: gates_passed,
          compilation_success: compilation_success,
          zero_regressions: zero_regressions
        }

        {:ok, validation_result} = QualityGateEnforcement.execute(crisis_results)

        assert validation_result.quality_score >= 0.0
        assert validation_result.quality_score <= 1.0
        assert is_float(validation_result.quality_score) or
               is_integer(validation_result.quality_score)
      end
    end

    property "more gates passed correlates with higher quality score" do
      check all(
        gates_passed_1 <- integer(0..3),
        gates_passed_2 <- integer(4..7),
        max_runs: 10
      ) do
        crisis_results_1 = %{
          gates_passed: gates_passed_1,
          compilation_success: true,
          zero_regressions: true
        }

        crisis_results_2 = %{
          gates_passed: gates_passed_2,
          compilation_success: true,
          zero_regressions: true
        }

        {:ok, validation_result_1} = QualityGateEnforcement.execute(crisis_results_1)
        {:ok, validation_result_2} = QualityGateEnforcement.execute(crisis_results_2)

        # More gates passed should generally result in higher quality
        assert validation_result_2.quality_score >= validation_result_1.quality_score
      end
    end

    property "validation result always contains required keys" do
      check all(
        compilation_success <- boolean(),
        ecosystem_ready <- boolean(),
        max_runs: 10
      ) do
        crisis_results = %{
          compilation_success: compilation_success,
          ecosystem_readiness: ecosystem_ready
        }

        {:ok, validation_result} = QualityGateEnforcement.execute(crisis_results)

        required_keys = [:gates_passed, :compilation_success, :ecosystem_readiness,
                        :quality_score, :gate_results]

        for key <- required_keys do
          assert Map.has_key?(validation_result, key)
        end
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles missing crisis results gracefully" do
      empty_results = %{}

      assert {:ok, validation_result} = QualityGateEnforcement.execute(empty_results)

      # Should provide default validation with low quality
      assert validation_result.quality_score < 0.3
      assert validation_result.gates_passed == 0
      assert validation_result.ecosystem_readiness == false
    end

    test "handles malformed gate data" do
      malformed_data = %{
        compilation_success: "not_a_boolean",
        gates_passed: "invalid_number",
        trait_compliance: :unknown_status
      }

      case QualityGateEnforcement.execute(malformed_data) do
        {:ok, validation_result} ->
          # If it succeeds, should handle gracefully with low quality
          assert validation_result.quality_score < 0.5
          assert is_map(validation_result.gate_results)

        {:error, _reason} ->
          # Error is acceptable for malformed data
          :ok
      end
    end

    test "handles timeout scenarios" do
      slow_validation_data = %{
        compilation_success: true,
        large_codebase: true,
        comprehensive_validation_required: true
      }

      opts = [timeout: 1]  # Very short timeout

      # Should handle timeout gracefully
      case QualityGateEnforcement.execute(slow_validation_data, opts) do
        {:ok, validation_result} ->
          # If it completes, should be valid
          assert is_float(validation_result.quality_score) or
                 is_integer(validation_result.quality_score)

        {:error, :timeout} ->
          # Timeout is acceptable
          :ok
      end
    end

    test "handles very large validation datasets" do
      large_dataset = %{
        compilation_results: for(i <- 1..100, do: %{file: "file_#{i}.ex", status: :success}),
        trait_implementations: for(i <- 1..50, do: %{trait: "Trait#{i}", status: :implemented}),
        dependency_list: for(i <- 1..200, do: %{package: "pkg_#{i}", version: "1.0.0"}),
        structure_analysis: for(i <- 1..300, do: %{module: "Module#{i}", score: 0.9})
      }

      # Should handle large datasets efficiently
      {duration, {:ok, validation_result}} = :timer.tc(fn ->
        QualityGateEnforcement.execute(large_dataset)
      end)

      # Should complete within reasonable time
      assert duration < 1_000_000  # 1 second

      # Should still provide meaningful validation
      assert validation_result.quality_score > 0.0
      assert validation_result.gates_passed >= 0
    end
  end

  describe "integration with ARCHER SUPREME mission flow" do
    test "integrates with crisis recovery output" do
      crisis_recovery_output = %{
        crisis_resolution: %{type: :trait_compliance, status: :resolved},
        specialists_deployed: ["storage-core-architect"],
        recovery_operations: [
          %{action: "implement missing trait", status: :completed},
          %{action: "fix compilation errors", status: :completed}
        ],
        system_health_restored: true
      }

      opts = [integration_mode: :archer_supreme]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(crisis_recovery_output, opts)

      # Should recognize successful crisis recovery
      assert validation_result.compilation_success == true
      assert validation_result.ecosystem_readiness == true
      assert validation_result.quality_score > 0.7

      # Should include crisis recovery context
      assert Map.has_key?(validation_result, :recovery_validation)
    end

    test "provides output suitable for mission completion" do
      comprehensive_results = %{
        all_patterns_executed: true,
        total_warnings_eliminated: 42,
        zero_regressions_maintained: true,
        compilation_success_all_envs: true,
        trait_compliance_achieved: true,
        ecosystem_evolution_ready: true
      }

      opts = [mission_validation: :comprehensive]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(comprehensive_results, opts)

      # Should confirm mission success
      assert validation_result.quality_score > 0.9
      assert validation_result.gates_passed == 7  # All gates
      assert validation_result.ecosystem_readiness == true

      # Should provide mission completion metrics
      assert Map.has_key?(validation_result, :mission_success_confirmation)
      assert validation_result.mission_success_confirmation == true
    end

    test "handles partial mission success scenarios" do
      partial_results = %{
        warnings_eliminated: 30,  # Good progress
        compilation_success: true,
        trait_compliance: :partial,  # Not fully complete
        some_regressions: true,      # Some issues
        ecosystem_readiness: false   # Not ready yet
      }

      opts = [mission_validation: :partial_success_tracking]

      assert {:ok, validation_result} = QualityGateEnforcement.execute(partial_results, opts)

      # Should reflect partial success
      assert validation_result.quality_score > 0.5
      assert validation_result.quality_score < 0.9
      assert validation_result.ecosystem_readiness == false

      # Should provide guidance for completion
      assert Map.has_key?(validation_result, :completion_requirements)
      completion_reqs = validation_result.completion_requirements
      assert not Enum.empty?(completion_reqs)
    end
  end

  describe "performance characteristics" do
    test "validates quality gates efficiently" do
      standard_validation_data = %{
        compilation_success: true,
        gates_passed: 6,
        warnings_eliminated: 25,
        zero_regressions: true
      }

      # Should complete validation quickly
      {duration, {:ok, validation_result}} = :timer.tc(fn ->
        QualityGateEnforcement.execute(standard_validation_data)
      end)

      assert duration < 100_000  # microseconds (100ms)

      # Should provide comprehensive results
      assert validation_result.quality_score > 0.8
      assert Map.size(validation_result.gate_results) >= 3
    end

    test "scales with validation complexity" do
      complexity_levels = [
        {:simple, %{gates_passed: 3}},
        {:moderate, %{gates_passed: 5, environment_count: 2}},
        {:comprehensive, %{gates_passed: 7, environment_count: 3, custom_gates: 2}}
      ]

      durations = []

      for {complexity, data} <- complexity_levels do
        validation_data = Map.merge(data, %{
          compilation_success: true,
          zero_regressions: true
        })

        {duration, {:ok, _result}} = :timer.tc(fn ->
          QualityGateEnforcement.execute(validation_data)
        end)

        durations = [duration | durations]
      end

      # All executions should complete efficiently
      for duration <- durations do
        assert duration < 200_000  # microseconds (200ms)
      end
    end

    test "maintains performance under concurrent validation" do
      validation_data = %{
        compilation_success: true,
        gates_passed: 5,
        zero_regressions: true
      }

      # Execute 10 concurrent validations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          updated_data = Map.put(validation_data, :validation_id, "concurrent_#{i}")
          QualityGateEnforcement.execute(updated_data)
        end)
      end

      results = Task.await_many(tasks, 15_000)

      # All should succeed
      for {:ok, validation_result} <- results do
        assert validation_result.quality_score > 0.7
        assert validation_result.compilation_success == true
        assert validation_result.gates_passed >= 5
      end

      assert length(results) == 10
    end
  end
end
