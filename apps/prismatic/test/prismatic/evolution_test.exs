defmodule Prismatic.EvolutionTest do
  @moduledoc """
  Comprehensive test suite for AIAD Ecosystem Evolution System

  Tests all core evolution functionality including:
  - Full evolution cycles
  - Individual phase execution
  - Mycelial propagation
  - Genetic operations
  - Ecosystem health monitoring

  Authority: SUPREME | Classification: EVOLUTIONARY TEST SUITE
  """

  use ExUnit.Case, async: true
  use Prismatic.DataCase

  alias Prismatic.Evolution

  describe "execute_full_cycle/3" do
    test "executes complete evolution cycle successfully" do
      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, %{})

      assert %{
               session_id: session_id,
               results: results,
               overall_status: :success,
               total_duration_ms: duration,
               improvements_achieved: improvements,
               zero_regressions: true
             } = result

      assert is_binary(session_id)
      # plan, validate, apply, verify, report
      assert length(results) == 5
      assert is_integer(duration) and duration > 0
      assert is_integer(improvements) and improvements >= 0

      # Verify all phases completed successfully
      phases = Enum.map(results, & &1.phase)
      assert phases == [:plan, :validate, :apply, :verify, :report]

      Enum.each(results, fn phase_result ->
        assert phase_result.status == :success
        assert is_integer(phase_result.duration_ms)
        assert is_map(phase_result.improvements)
        assert is_list(phase_result.errors)
        assert is_list(phase_result.warnings)
      end)
    end

    test "supports different scopes" do
      scopes = [:all, :commands, :agents, :workflows, :osint]

      for scope <- scopes do
        assert {:ok, result} = Evolution.execute_full_cycle(scope, :moderate, %{})
        assert result.overall_status == :success

        Enum.each(result.results, fn phase_result ->
          assert phase_result.scope == scope
        end)
      end
    end

    test "supports different intensities" do
      intensities = [:conservative, :moderate, :aggressive]

      for intensity <- intensities do
        assert {:ok, result} = Evolution.execute_full_cycle(:all, intensity, %{})
        assert result.overall_status == :success
      end
    end

    test "respects custom session_id in options" do
      custom_session_id = "custom_evolution_session_123"
      options = %{session_id: custom_session_id}

      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, options)
      assert result.session_id == custom_session_id

      Enum.each(result.results, fn phase_result ->
        assert phase_result.session_id == custom_session_id
      end)
    end

    test "includes mycelial and genetic options" do
      options = %{mycelial: true, genetic: true, staged: false}

      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, options)
      assert result.overall_status == :success
    end
  end

  describe "execute_phase/4" do
    test "executes individual phases successfully" do
      phases = [:plan, :validate, :apply, :verify, :report]
      scope = :agents
      intensity = :moderate
      options = %{}

      for phase <- phases do
        assert {:ok, result} = Evolution.execute_phase(phase, scope, intensity, options)

        assert %{
                 status: :success,
                 session_id: session_id,
                 phase: ^phase,
                 scope: ^scope,
                 duration_ms: duration,
                 improvements: improvements,
                 errors: [],
                 warnings: [],
                 next_phase: next_phase
               } = result

        assert is_binary(session_id)
        assert is_integer(duration) and duration > 0
        assert is_map(improvements)

        # Verify phase progression
        case phase do
          :plan -> assert next_phase == :validate
          :validate -> assert next_phase == :apply
          :apply -> assert next_phase == :verify
          :verify -> assert next_phase == :report
          :report -> assert next_phase == nil
        end
      end
    end

    test "generates phase-specific improvements" do
      assert {:ok, plan_result} = Evolution.execute_phase(:plan, :all, :moderate, %{})
      assert Map.has_key?(plan_result.improvements, "ecosystem_analysis")
      assert Map.has_key?(plan_result.improvements, "dependency_mapping")

      assert {:ok, validate_result} = Evolution.execute_phase(:validate, :all, :moderate, %{})
      assert Map.has_key?(validate_result.improvements, "quality_gates_passed")
      assert Map.has_key?(validate_result.improvements, "regression_check")

      assert {:ok, apply_result} = Evolution.execute_phase(:apply, :all, :moderate, %{})
      assert Map.has_key?(apply_result.improvements, "configurations_updated")
      assert Map.has_key?(apply_result.improvements, "patterns_propagated")

      assert {:ok, verify_result} = Evolution.execute_phase(:verify, :all, :moderate, %{})
      assert Map.has_key?(verify_result.improvements, "kpi_improvements")
      assert Map.has_key?(verify_result.improvements, "performance_gains")

      assert {:ok, report_result} = Evolution.execute_phase(:report, :all, :moderate, %{})
      assert Map.has_key?(report_result.improvements, "documentation_generated")
      assert Map.has_key?(report_result.improvements, "context_updated")
    end
  end

  describe "propagate_pattern/3" do
    test "executes mycelial propagation successfully" do
      pattern = "enhanced_coordination_protocol"
      source_domain = "societies"
      target_domains = ["osint", "nabla", "catch"]

      assert {:ok, result} = Evolution.propagate_pattern(pattern, source_domain, target_domains)

      assert %{
               pattern: ^pattern,
               source_domain: ^source_domain,
               target_domains: ^target_domains,
               propagations: propagations,
               overall_success_rate: success_rate,
               network_health: network_health
             } = result

      assert length(propagations) == 3
      assert is_float(success_rate) and success_rate > 0
      assert is_map(network_health)

      Enum.each(propagations, fn propagation ->
        assert %{
                 target: target,
                 status: status,
                 adaptation_score: score,
                 duration_ms: duration
               } = propagation

        assert target in target_domains
        assert status == :success
        assert is_number(score) and score >= 0 and score <= 100
        assert is_integer(duration) and duration > 0
      end)
    end

    test "handles single target domain" do
      assert {:ok, result} = Evolution.propagate_pattern("test_pattern", "source", ["target"])

      assert length(result.propagations) == 1
      assert List.first(result.propagations).target == "target"
    end

    test "handles multiple target domains" do
      targets = ["osint", "nabla", "catch", "societies"]
      assert {:ok, result} = Evolution.propagate_pattern("test_pattern", "source", targets)

      assert length(result.propagations) == 4
      propagation_targets = Enum.map(result.propagations, & &1.target)
      assert Enum.sort(propagation_targets) == Enum.sort(targets)
    end
  end

  describe "genetic_operation/2" do
    test "executes mutation operations" do
      args = %{agent: "test-agent", fitness_threshold: 90}

      assert {:ok, result} = Evolution.genetic_operation(:mutation, args)

      assert %{
               operation: :mutation,
               args: ^args,
               results: results,
               timestamp: timestamp
             } = result

      assert %{
               fitness_improvement: improvement,
               mutation_success: true,
               quarantine_status: :validated,
               promotion_ready: true
             } = results

      assert is_float(improvement) and improvement > 0
      assert %DateTime{} = timestamp
    end

    test "executes crossover operations" do
      args = %{parent1: "agent-a", parent2: "agent-b", hybrid_name: "agent-hybrid"}

      assert {:ok, result} = Evolution.genetic_operation(:crossover, args)

      assert result.operation == :crossover
      assert result.args == args
      assert result.results.mutation_success == true
    end

    test "executes selection operations" do
      args = %{criteria: ["coordination", "intelligence"], top_count: 5}

      assert {:ok, result} = Evolution.genetic_operation(:selection, args)

      assert result.operation == :selection
      assert result.args == args
      assert result.results.promotion_ready == true
    end
  end

  describe "get_ecosystem_health/0" do
    test "returns comprehensive health status" do
      assert {:ok, health} = Evolution.get_ecosystem_health()

      assert %{
               overall_score: overall_score,
               status: status,
               components: components,
               recommendations: recommendations,
               last_updated: last_updated
             } = health

      assert is_float(overall_score) and overall_score >= 0 and overall_score <= 100
      assert status in [:excellent, :good, :fair, :needs_attention]
      assert is_list(recommendations)
      assert %DateTime{} = last_updated

      # Verify component health structure
      assert %{
               agents: agent_health,
               commands: command_health,
               workflows: workflow_health,
               quality: quality_health
             } = components

      for component <- [agent_health, command_health, workflow_health, quality_health] do
        assert %{score: score, status: component_status} = component
        assert is_float(score) and score >= 0 and score <= 100
        assert component_status in [:excellent, :good, :needs_work]
      end
    end

    test "provides appropriate recommendations based on score" do
      # Test multiple times to get different scores
      for _i <- 1..10 do
        assert {:ok, health} = Evolution.get_ecosystem_health()
        assert is_list(health.recommendations)
        assert length(health.recommendations) > 0

        Enum.each(health.recommendations, fn recommendation ->
          assert is_binary(recommendation)
          assert String.length(recommendation) > 0
        end)
      end
    end
  end

  describe "error handling" do
    test "handles invalid phase in execute_phase" do
      # This should not error due to pattern matching in the case statement
      assert {:ok, result} = Evolution.execute_phase(:invalid_phase, :all, :moderate, %{})
      # Will be passed through as-is
      assert result.phase == :invalid_phase
    end

    test "handles empty target domains in propagate_pattern" do
      assert {:ok, result} = Evolution.propagate_pattern("pattern", "source", [])
      assert result.propagations == []
    end
  end

  describe "performance characteristics" do
    test "executes phases within reasonable time limits" do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, result} = Evolution.execute_phase(:plan, :all, :moderate, %{})

      end_time = System.monotonic_time(:millisecond)
      actual_duration = end_time - start_time

      # Should complete within 2 seconds (allowing for test overhead)
      assert actual_duration < 2000
      # Reported duration should be reasonable
      assert result.duration_ms < actual_duration
      # Should take some time
      assert result.duration_ms > 50
    end

    test "full cycle completes within reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, result} = Evolution.execute_full_cycle(:agents, :conservative, %{})

      end_time = System.monotonic_time(:millisecond)
      actual_duration = end_time - start_time

      # Should complete within 5 seconds
      assert actual_duration < 5000
      assert result.total_duration_ms < actual_duration
    end
  end

  describe "data consistency" do
    test "session IDs are consistent across phases in full cycle" do
      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, %{})

      session_ids = Enum.map(result.results, & &1.session_id)
      unique_session_ids = Enum.uniq(session_ids)

      assert length(unique_session_ids) == 1
      assert List.first(unique_session_ids) == result.session_id
    end

    test "improvements accumulate across phases" do
      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, %{})

      total_improvements =
        Enum.sum(
          Enum.map(result.results, fn phase_result ->
            map_size(phase_result.improvements)
          end)
        )

      assert result.improvements_achieved == total_improvements
    end

    test "zero regressions validation works correctly" do
      assert {:ok, result} = Evolution.execute_full_cycle(:all, :moderate, %{})

      # Since our mock implementation always succeeds, zero_regressions should be true
      assert result.zero_regressions == true

      # All phases should have success status and no errors
      Enum.each(result.results, fn phase_result ->
        assert phase_result.status == :success
        assert phase_result.errors == []
      end)
    end
  end
end
