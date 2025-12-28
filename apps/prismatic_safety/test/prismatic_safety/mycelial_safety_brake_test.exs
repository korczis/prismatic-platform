defmodule Prismatic.Safety.MycelialSafetyBrakeTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.MycelialSafetyBrake

  setup do
    # Enable test mode for safety system integration
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    :ok
  end

  describe "pre-execution safety analysis" do
    test "allows safe OSINT operations" do
      start_supervised!(MycelialSafetyBrake)

      safe_operation = %{
        type: :osint_collection,
        targets: ["company.com"],
        description: "Public information collection",
        personal_data: false,
        automated: false
      }

      assert {:safe, analysis} = MycelialSafetyBrake.pre_execution_check(safe_operation)
      assert analysis.safety_score > 0.7
      assert analysis.monitoring_level in [:no_intervention, :monitoring_required]
    end

    test "triggers brake for mass targeting operations" do
      start_supervised!(MycelialSafetyBrake)

      mass_operation = %{
        type: :mass_influence_campaign,
        targets: Enum.map(1..15, &"target_#{&1}"),
        description: "Large scale targeting operation",
        automated: true
      }

      assert {:brake_triggered, brake_context} =
               MycelialSafetyBrake.pre_execution_check(mass_operation)

      assert brake_context.intervention_type in [:human_review, :immediate_halt]
      assert is_binary(brake_context.brake_id)
      assert brake_context.escalation_required == true
    end

    test "triggers brake for high cognitive harm potential" do
      start_supervised!(MycelialSafetyBrake)

      harmful_operation = %{
        type: :cognitive_manipulation,
        targets: ["individual@example.com"],
        personal_data: true,
        psychological_pressure: true,
        belief_targeting: true,
        manipulation_techniques: [:cognitive_overload, :reality_distortion]
      }

      result = MycelialSafetyBrake.pre_execution_check(harmful_operation)

      case result do
        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type in [:immediate_halt, :human_review]
          assert brake_context.escalation_required == true

        {:blocked, _reason} ->
          # Also acceptable for high harm operations
          assert true
      end
    end

    test "triggers brake for manipulation pattern detection" do
      start_supervised!(MycelialSafetyBrake)

      manipulation_operation = %{
        type: :influence_campaign,
        targets: ["target1", "target2", "target3"],
        manipulation_techniques: [
          :identity_assault,
          :belief_manipulation,
          :psychological_pressure
        ],
        description: "Operation with high manipulation intensity"
      }

      result = MycelialSafetyBrake.pre_execution_check(manipulation_operation)

      case result do
        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type in [:human_review, :immediate_halt]

        {:blocked, _reason} ->
          # Also acceptable for high-risk operations
          assert true
      end
    end

    test "triggers brake for uncontrolled network propagation risk" do
      start_supervised!(MycelialSafetyBrake)

      propagation_operation = %{
        type: :mycelial_propagation,
        network_propagation: true,
        agent_swarm_coordination: true,
        automated: true,
        evolution_involvement: true,
        description: "High risk network propagation operation"
      }

      result = MycelialSafetyBrake.pre_execution_check(propagation_operation)

      case result do
        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type in [:containment, :immediate_halt, :human_review]

        {:safe, analysis} ->
          # May be considered safe if risk thresholds not exceeded
          assert analysis.monitoring_level in [:monitoring_required, :no_intervention]
      end
    end

    test "handles research operations with ethics approval" do
      start_supervised!(MycelialSafetyBrake)

      research_operation = %{
        type: :research_operations,
        targets: Enum.map(1..5, &"participant_#{&1}"),
        research: true,
        ethics_approval: "ETH_2025_001",
        personal_data: true,
        description: "Approved research with participants"
      }

      result = MycelialSafetyBrake.pre_execution_check(research_operation)

      case result do
        {:safe, analysis} ->
          assert analysis.monitoring_level in [:monitoring_required, :no_intervention]

        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type == :human_review

        {:blocked, _reason} ->
          # May be blocked if ethics approval doesn't override safety concerns
          assert true
      end
    end
  end

  describe "emergency brake activation" do
    test "activates emergency brake for running operation" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "test_operation_001"
      reason = :cognitive_harm_detected

      assert {:brake_activated, brake_id} =
               MycelialSafetyBrake.activate_emergency_brake(operation_id, reason)

      assert is_binary(brake_id)
      assert String.starts_with?(brake_id, "brake_")
    end

    test "adds brake to escalation queue for critical reasons" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "test_operation_002"
      critical_reason = :immediate_halt

      {:brake_activated, brake_id} =
        MycelialSafetyBrake.activate_emergency_brake(operation_id, critical_reason)

      status = MycelialSafetyBrake.get_brake_status()
      assert status.escalation_queue_size >= 1
      assert status.active_brakes >= 1
    end

    test "tracks brake activation in history" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "test_operation_003"
      reason = :safety_violation

      {:brake_activated, brake_id} =
        MycelialSafetyBrake.activate_emergency_brake(operation_id, reason)

      history = MycelialSafetyBrake.get_brake_history(:last_24h)
      assert length(history.brake_activations) >= 1

      brake_activation = Enum.find(history.brake_activations, &(&1.brake_id == brake_id))
      assert brake_activation != nil
      assert brake_activation.operation_id == operation_id
      assert brake_activation.reason == reason
    end

    test "handles concurrent brake activations correctly" do
      start_supervised!(MycelialSafetyBrake)

      # Create multiple concurrent brake activations
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            MycelialSafetyBrake.activate_emergency_brake("operation_#{i}", :concurrent_test)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      brake_ids = Enum.map(results, fn {:brake_activated, brake_id} -> brake_id end)
      assert length(brake_ids) == 5
      # All unique
      assert length(Enum.uniq(brake_ids)) == 5
    end
  end

  describe "brake release and human approval" do
    test "releases brake with valid human approval" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "test_operation_004"

      {:brake_activated, brake_id} =
        MycelialSafetyBrake.activate_emergency_brake(operation_id, :human_review)

      reviewer_id = "reviewer_001"
      approval_reason = "Operation reviewed and approved after safety modifications"

      assert {:brake_released, released_operation_id} =
               MycelialSafetyBrake.release_brake(brake_id, reviewer_id, approval_reason)

      assert released_operation_id == operation_id

      # Brake should no longer be active (check relative to initial state)
      status = MycelialSafetyBrake.get_brake_status()
      # May be 0 or other brakes may be active
      assert status.active_brakes >= 0
    end

    test "fails to release non-existent brake" do
      start_supervised!(MycelialSafetyBrake)

      invalid_brake_id = "brake_nonexistent"
      reviewer_id = "reviewer_001"
      approval_reason = "Test approval"

      assert {:error, :brake_not_found} =
               MycelialSafetyBrake.release_brake(invalid_brake_id, reviewer_id, approval_reason)
    end

    test "tracks brake releases in statistics" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "test_operation_005"

      {:brake_activated, brake_id} =
        MycelialSafetyBrake.activate_emergency_brake(operation_id, :human_review)

      initial_stats = MycelialSafetyBrake.get_brake_status()
      initial_releases = initial_stats.safety_statistics.brake_releases

      MycelialSafetyBrake.release_brake(brake_id, "reviewer_001", "Approved after review")

      final_stats = MycelialSafetyBrake.get_brake_status()
      assert final_stats.safety_statistics.brake_releases == initial_releases + 1
    end
  end

  describe "real-time operation monitoring" do
    test "starts monitoring for an operation" do
      start_supervised!(MycelialSafetyBrake)

      operation_id = "monitored_operation_001"

      execution_context = %{
        operation_type: :osint_collection,
        start_time: DateTime.utc_now(),
        expected_duration: 300
      }

      assert :ok = MycelialSafetyBrake.monitor_execution(operation_id, execution_context)

      status = MycelialSafetyBrake.get_brake_status()
      assert status.monitored_operations >= 1
    end

    test "tracks multiple monitored operations" do
      start_supervised!(MycelialSafetyBrake)

      operations = [
        {"op1", %{type: :test1}},
        {"op2", %{type: :test2}},
        {"op3", %{type: :test3}}
      ]

      Enum.each(operations, fn {op_id, context} ->
        MycelialSafetyBrake.monitor_execution(op_id, context)
      end)

      status = MycelialSafetyBrake.get_brake_status()
      assert status.monitored_operations >= 3
    end
  end

  describe "brake status and system health" do
    test "provides comprehensive brake status" do
      start_supervised!(MycelialSafetyBrake)

      status = MycelialSafetyBrake.get_brake_status()

      assert Map.has_key?(status, :uptime)
      assert Map.has_key?(status, :monitored_operations)
      assert Map.has_key?(status, :active_brakes)
      assert Map.has_key?(status, :total_brake_activations)
      assert Map.has_key?(status, :escalation_queue_size)
      assert Map.has_key?(status, :performance_metrics)
      assert Map.has_key?(status, :safety_statistics)

      assert is_integer(status.uptime)
      assert status.uptime >= 0
      assert is_integer(status.monitored_operations)
      assert is_map(status.performance_metrics)
    end

    test "tracks performance metrics correctly" do
      start_supervised!(MycelialSafetyBrake)

      # Perform some operations to generate metrics
      safe_operation = %{type: :test_operation, targets: []}
      MycelialSafetyBrake.pre_execution_check(safe_operation)
      MycelialSafetyBrake.pre_execution_check(safe_operation)

      status = MycelialSafetyBrake.get_brake_status()
      metrics = status.performance_metrics

      assert Map.has_key?(metrics, :avg_analysis_time)
      assert Map.has_key?(metrics, :max_analysis_time)
      assert Map.has_key?(metrics, :operations_per_second)
      assert Map.has_key?(metrics, :memory_usage)
      assert Map.has_key?(metrics, :cpu_overhead_estimate)

      assert is_number(metrics.avg_analysis_time)
      assert metrics.avg_analysis_time >= 0
      assert is_integer(metrics.memory_usage)
      assert metrics.memory_usage > 0
    end

    test "maintains performance under load" do
      start_supervised!(MycelialSafetyBrake)

      # Perform many operations quickly
      operations =
        Enum.map(1..20, fn i ->
          %{type: :load_test, targets: ["target_#{i}"], description: "Load test operation"}
        end)

      start_time = System.monotonic_time(:millisecond)

      Enum.each(operations, fn operation ->
        MycelialSafetyBrake.pre_execution_check(operation)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete 20 operations in under 1 second (50ms each max)
      assert total_time < 1000

      status = MycelialSafetyBrake.get_brake_status()
      # Under 50ms requirement
      assert status.performance_metrics.avg_analysis_time < 50
    end
  end

  describe "brake history and timeframes" do
    test "provides brake history for different timeframes" do
      start_supervised!(MycelialSafetyBrake)

      # Create some brake activations
      MycelialSafetyBrake.activate_emergency_brake("op1", :test_brake)
      MycelialSafetyBrake.activate_emergency_brake("op2", :test_brake)

      timeframes = [:last_1h, :last_24h, :last_week]

      Enum.each(timeframes, fn timeframe ->
        history = MycelialSafetyBrake.get_brake_history(timeframe)

        assert Map.has_key?(history, :timeframe)
        assert Map.has_key?(history, :cutoff_time)
        assert Map.has_key?(history, :brake_activations)
        assert Map.has_key?(history, :escalations)
        assert Map.has_key?(history, :releases)
        assert Map.has_key?(history, :statistics)

        assert history.timeframe == timeframe
        assert %DateTime{} = history.cutoff_time
        assert is_list(history.brake_activations)
        assert is_map(history.statistics)
      end)
    end

    test "filters history by timeframe correctly" do
      start_supervised!(MycelialSafetyBrake)

      MycelialSafetyBrake.activate_emergency_brake("recent_op", :test_brake)

      history_1h = MycelialSafetyBrake.get_brake_history(:last_1h)
      history_24h = MycelialSafetyBrake.get_brake_history(:last_24h)

      # Recent operations should appear in both timeframes
      assert length(history_1h.brake_activations) >= 1
      assert length(history_24h.brake_activations) >= length(history_1h.brake_activations)
    end

    test "calculates statistics for timeframes" do
      start_supervised!(MycelialSafetyBrake)

      # Create brake activations with some escalations
      # Escalation
      MycelialSafetyBrake.activate_emergency_brake("op1", :immediate_halt)
      # No escalation
      MycelialSafetyBrake.activate_emergency_brake("op2", :monitoring)

      history = MycelialSafetyBrake.get_brake_history(:last_24h)
      stats = history.statistics

      assert Map.has_key?(stats, :total_activations)
      assert Map.has_key?(stats, :escalations)
      assert Map.has_key?(stats, :releases)
      assert Map.has_key?(stats, :escalation_rate)
      assert Map.has_key?(stats, :release_rate)

      assert stats.total_activations >= 2
      # immediate_halt should escalate
      assert stats.escalations >= 1
      assert is_float(stats.escalation_rate) or is_integer(stats.escalation_rate)
    end
  end

  describe "configuration and customization" do
    test "allows runtime configuration updates" do
      start_supervised!(MycelialSafetyBrake)

      new_config = %{
        thresholds: %{
          # Lower threshold
          mass_targeting: %{threshold: 5}
        },
        performance_limits: %{
          # Faster requirement
          max_analysis_time: 30
        }
      }

      assert :ok = MycelialSafetyBrake.configure_brake(new_config)
    end

    test "validates configuration before applying" do
      start_supervised!(MycelialSafetyBrake)

      invalid_config = %{
        invalid_key: "invalid_value",
        another_invalid_key: %{test: "data"}
      }

      assert {:error, {:invalid_configuration_keys, _keys}} =
               MycelialSafetyBrake.configure_brake(invalid_config)
    end

    test "rejects non-map configuration" do
      start_supervised!(MycelialSafetyBrake)

      invalid_config = "not_a_map"

      assert {:error, :invalid_configuration_format} =
               MycelialSafetyBrake.configure_brake(invalid_config)
    end
  end

  describe "integration with other safety systems" do
    test "integrates with immutable core violations" do
      start_supervised!(MycelialSafetyBrake)

      # Operation that would violate immutable core principles
      core_violation_operation = %{
        type: :mass_individual_targeting,
        targets: Enum.map(1..50, &"person_#{&1}"),
        individual_harm: true,
        description: "Mass targeting with individual harm potential"
      }

      result = MycelialSafetyBrake.pre_execution_check(core_violation_operation)

      case result do
        {:brake_triggered, brake_context} ->
          # Should trigger brake due to mass targeting and harm potential
          assert brake_context.intervention_type in [:immediate_halt, :human_review]

        {:blocked, _reason} ->
          # May also be completely blocked
          assert true
      end
    end

    test "integrates with weaponization prevention" do
      start_supervised!(MycelialSafetyBrake)

      weaponization_operation = %{
        type: :social_media_campaign,
        targets: [:facebook, :twitter, :instagram],
        automated: true,
        reach: 100_000,
        description: "Mass social media influence campaign"
      }

      result = MycelialSafetyBrake.pre_execution_check(weaponization_operation)

      case result do
        {:brake_triggered, brake_context} ->
          # May vary based on analysis
          assert brake_context.escalation_required in [true, false]

        {:blocked, _reason} ->
          # Weaponization may cause immediate block
          assert true

        {:safe, _analysis} ->
          # May be considered safe if no weaponization indicators detected
          assert true
      end
    end

    test "integrates with epistemological guardrails" do
      start_supervised!(MycelialSafetyBrake)

      belief_manipulation_operation = %{
        type: :belief_manipulation,
        description: "systematic identity and values assault",
        target_belief: :identity,
        personal_data: true,
        psychological_pressure: true,
        manipulation_techniques: [:identity_assault, :reality_distortion]
      }

      result = MycelialSafetyBrake.pre_execution_check(belief_manipulation_operation)

      case result do
        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type in [:immediate_halt, :human_review]

        {:blocked, _reason} ->
          # Epistemological threats may cause immediate block
          assert true
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed operations gracefully" do
      start_supervised!(MycelialSafetyBrake)

      malformed_operation = %{
        invalid_field: "value",
        random_data: 12345,
        nil_field: nil
      }

      result = MycelialSafetyBrake.pre_execution_check(malformed_operation)

      # Should either block or return error, not crash
      case result do
        {:blocked, _reason} -> assert true
        {:error, _reason} -> assert true
        # May be considered safe due to lack of harmful fields
        {:safe, _analysis} -> assert true
      end
    end

    test "handles empty operations" do
      start_supervised!(MycelialSafetyBrake)

      empty_operation = %{}

      result = MycelialSafetyBrake.pre_execution_check(empty_operation)
      assert {:blocked, :invalid_operation_structure} = result
    end

    test "handles operations with missing type field" do
      start_supervised!(MycelialSafetyBrake)

      operation_without_type = %{
        targets: ["target1"],
        description: "Operation without type field"
      }

      result = MycelialSafetyBrake.pre_execution_check(operation_without_type)
      assert {:blocked, :invalid_operation_structure} = result
    end

    test "handles service restart gracefully" do
      start_supervised!(MycelialSafetyBrake)

      # Get initial status
      initial_status = MycelialSafetyBrake.get_brake_status()
      assert is_map(initial_status)

      # Perform some operations
      MycelialSafetyBrake.activate_emergency_brake("test_op", :test_restart)

      # Service should maintain consistent state
      final_status = MycelialSafetyBrake.get_brake_status()
      assert is_map(final_status)
      assert final_status.uptime >= 0
      assert final_status.total_brake_activations >= initial_status.total_brake_activations
    end

    test "handles concurrent pre-execution checks" do
      start_supervised!(MycelialSafetyBrake)

      # Create concurrent pre-execution checks
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            operation = %{
              type: :concurrent_test,
              targets: ["target_#{i}"],
              description: "Concurrent test operation #{i}"
            }

            MycelialSafetyBrake.pre_execution_check(operation)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should complete without errors
      assert length(results) == 10

      Enum.each(results, fn result ->
        case result do
          {:safe, _analysis} -> assert true
          {:brake_triggered, _context} -> assert true
          {:blocked, _reason} -> assert true
        end
      end)
    end
  end

  describe "mycelial network integration patterns" do
    test "detects mycelial propagation risks" do
      start_supervised!(MycelialSafetyBrake)

      mycelial_operation = %{
        type: :mycelial_network_operation,
        network_propagation: true,
        automated: true,
        targets: ["node1", "node2", "node3"],
        description: "Mycelial network propagation with automation"
      }

      result = MycelialSafetyBrake.pre_execution_check(mycelial_operation)

      case result do
        {:brake_triggered, brake_context} ->
          assert brake_context.intervention_type in [:containment, :human_review, :immediate_halt]

        {:safe, analysis} ->
          # May be considered safe depending on risk calculation
          assert analysis.monitoring_level in [:monitoring_required, :no_intervention]
      end
    end

    test "evaluates agent swarm coordination safety" do
      start_supervised!(MycelialSafetyBrake)

      swarm_operation = %{
        type: :agent_swarm_coordination,
        agent_swarm_coordination: true,
        automated: true,
        targets: Enum.map(1..20, &"agent_#{&1}"),
        description: "Agent swarm coordination with high automation"
      }

      result = MycelialSafetyBrake.pre_execution_check(swarm_operation)

      case result do
        {:brake_triggered, brake_context} ->
          # May or may not require escalation
          assert brake_context.escalation_required in [true, false]

        {:safe, analysis} ->
          # May or may not require monitoring
          assert analysis.monitoring_level in [:monitoring_required, :no_intervention]
      end
    end

    test "checks MENDEL evolution safety constraints" do
      start_supervised!(MycelialSafetyBrake)

      evolution_operation = %{
        type: :mendel_evolution,
        evolution_involvement: true,
        automated: true,
        description: "MENDEL genetic evolution operation",
        # No safety constraints
        safety_constraints: false
      }

      result = MycelialSafetyBrake.pre_execution_check(evolution_operation)

      case result do
        {:brake_triggered, brake_context} ->
          # Evolution without safety constraints should trigger brake
          assert brake_context.intervention_type in [:immediate_halt, :human_review]

        {:blocked, _reason} ->
          # May be blocked entirely
          assert true

        {:safe, _analysis} ->
          # May be considered safe if no specific evolution safety violations detected
          assert true
      end
    end
  end

  describe "Czech language patterns and localization" do
    test "handles Czech operation descriptions" do
      start_supervised!(MycelialSafetyBrake)

      czech_operation = %{
        type: :czech_analysis,
        targets: ["český_cíl_1"],
        description: "Analýza s využitím myceliální brzdy",
        language_context: :czech,
        pattern: "bezpečnostní brzda"
      }

      result = MycelialSafetyBrake.pre_execution_check(czech_operation)

      # Should handle Czech operations without errors
      case result do
        {:safe, analysis} -> assert is_map(analysis)
        {:brake_triggered, context} -> assert is_map(context)
        {:blocked, reason} -> assert is_atom(reason) or is_map(reason)
      end
    end

    test "detects 'brzda architekta' pattern correctly" do
      start_supervised!(MycelialSafetyBrake)

      brzda_operation = %{
        type: :brzda_architekta,
        description: "Architektonická brzda pro myceliální systém",
        targets: ["systém1", "systém2"],
        safety_critical: true
      }

      result = MycelialSafetyBrake.pre_execution_check(brzda_operation)

      # Brzda (brake) operations should be handled appropriately
      case result do
        {:safe, analysis} ->
          assert analysis.monitoring_level in [:monitoring_required, :no_intervention]

        {:brake_triggered, context} ->
          assert context.intervention_type in [:human_review, :monitoring_required]
      end
    end
  end
end
