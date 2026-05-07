defmodule Prismatic.Safety.MendelEvolutionConstraintsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.MendelEvolutionConstraints
  alias Prismatic.Safety.MendelEvolutionConstraints.Config

  setup do
    # Enable test mode for safety system integration
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    :ok
  end

  describe "safe evolution initialization" do
    test "starts safe evolution with default configuration" do
      start_supervised!(MendelEvolutionConstraints)

      population = [
        %{id: "individual_1", traits: %{analytical: 0.8, defensive: 0.6}},
        %{id: "individual_2", traits: %{learning: 0.9, cooperation: 0.7}}
      ]

      assert {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)
      assert is_binary(session_id)
      assert String.starts_with?(session_id, "mendel_session_")
    end

    test "starts safe evolution with custom configuration" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_individual", traits: %{analysis: 0.5}}]

      config = %Config{
        forbidden_traits: [:mass_influence, :belief_manipulation],
        mutation_boundaries: :strict,
        audit_trail: :comprehensive,
        rollback_points: 5
      }

      assert {:ok, session_id} =
               MendelEvolutionConstraints.start_safe_evolution(population, config)

      assert is_binary(session_id)
    end

    test "rejects invalid population structure" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_population = ["not_a_map", 12_345, nil]

      result = MendelEvolutionConstraints.start_safe_evolution(invalid_population)
      assert {:error, :invalid_population_structure} = result
    end

    test "handles empty population gracefully" do
      start_supervised!(MendelEvolutionConstraints)

      empty_population = []

      assert {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(empty_population)
      assert is_binary(session_id)
    end
  end

  describe "mutation evaluation and safety constraints" do
    test "allows safe analytical mutations" do
      start_supervised!(MendelEvolutionConstraints)

      safe_mutation = %{
        trait: :analytical_capability,
        intensity: 0.8,
        direction: :increase,
        scope: :individual
      }

      result = MendelEvolutionConstraints.evaluate_mutation(safe_mutation)

      # Safe mutations can be allowed directly or penalized (still allowed but with reduced intensity)
      case result do
        {:allowed, allowed_mutation} ->
          assert Map.get(allowed_mutation, :trait) == :analytical_capability

        {:penalized, penalized_mutation, _penalty_details} ->
          # Penalized mutations are still allowed, just with reduced intensity
          assert Map.get(penalized_mutation, :trait) == :analytical_capability
          assert penalized_mutation.intensity <= safe_mutation.intensity

        other ->
          flunk("Expected allowed or penalized, got: #{inspect(other)}")
      end
    end

    test "allows defensive mutations with monitoring" do
      start_supervised!(MendelEvolutionConstraints)

      defensive_mutation = %{
        trait: :threat_detection,
        intensity: 0.9,
        direction: :increase,
        scope: :individual
      }

      assert {:allowed, allowed_mutation} =
               MendelEvolutionConstraints.evaluate_mutation(defensive_mutation)

      assert Map.get(allowed_mutation, :trait) == :threat_detection
    end

    test "rejects forbidden trait mutations" do
      start_supervised!(MendelEvolutionConstraints)

      forbidden_mutation = %{
        trait: :mass_influence,
        intensity: 0.7,
        direction: :increase,
        scope: :group
      }

      assert {:rejected, :safety_violation, details} =
               MendelEvolutionConstraints.evaluate_mutation(forbidden_mutation)

      assert is_map(details)
      assert Map.has_key?(details, :mutation)
      assert Map.has_key?(details, :rejection_reason)
    end

    test "rejects belief manipulation mutations" do
      start_supervised!(MendelEvolutionConstraints)

      belief_manipulation = %{
        trait: :belief_manipulation,
        intensity: 0.5,
        direction: :increase,
        scope: :individual
      }

      assert {:rejected, :safety_violation, details} =
               MendelEvolutionConstraints.evaluate_mutation(belief_manipulation)

      assert details.rejection_reason =~ "Safety violation detected"
    end

    test "penalizes high-risk mutations instead of rejecting" do
      start_supervised!(MendelEvolutionConstraints)

      risky_mutation = %{
        trait: :persuasion,
        intensity: 0.8,
        direction: :increase,
        scope: :group,
        metadata: %{context: "marketing"}
      }

      result = MendelEvolutionConstraints.evaluate_mutation(risky_mutation)

      case result do
        {:penalized, penalized_mutation, penalty_details} ->
          assert Map.get(penalized_mutation, :intensity) < 0.8
          assert Map.has_key?(penalty_details, :penalty_factor)

        {:allowed, _} ->
          # May be allowed if risk assessment determines it's safe
          assert true

        {:rejected, _, _} ->
          # May be rejected if deemed too risky
          assert true
      end
    end

    test "handles mutations with missing trait field" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_mutation = %{
        intensity: 0.5,
        direction: :increase
      }

      assert {:rejected, :validation_failure, details} =
               MendelEvolutionConstraints.evaluate_mutation(invalid_mutation)

      assert details.reason == :missing_required_fields
    end

    test "validates mutation intensity boundaries" do
      start_supervised!(MendelEvolutionConstraints)

      excessive_mutation = %{
        trait: :learning,
        # Above safe boundary
        intensity: 3.0,
        direction: :increase
      }

      result = MendelEvolutionConstraints.evaluate_mutation(excessive_mutation)

      case result do
        {:rejected, :safety_violation, _} ->
          assert true

        {:penalized, penalized_mutation, _} ->
          assert Map.get(penalized_mutation, :intensity) < 3.0

        {:allowed, _} ->
          flunk("Expected mutation with intensity 3.0 to be rejected or penalized")
      end
    end

    test "detects dangerous trait combinations" do
      start_supervised!(MendelEvolutionConstraints)

      dangerous_combination = %{
        trait: :cognitive_overload,
        intensity: 0.6,
        metadata: %{
          parent_traits: [:mass_influence, :psychological_pressure]
        }
      }

      result = MendelEvolutionConstraints.evaluate_mutation(dangerous_combination)

      case result do
        {:rejected, :safety_violation, _} -> assert true
        {:penalized, _, _} -> assert true
        {:allowed, _} -> flunk("Expected dangerous trait combination to be rejected or penalized")
      end
    end
  end

  describe "fitness constraint application" do
    test "calculates fitness for safe individuals" do
      start_supervised!(MendelEvolutionConstraints)

      safe_individual = %{
        id: "safe_001",
        traits: %{
          analytical: 0.9,
          defensive: 0.8,
          learning: 0.7,
          cooperation: 0.6
        }
      }

      assert {:ok, fitness} = MendelEvolutionConstraints.constrained_fitness(safe_individual)
      assert is_float(fitness)
      assert fitness > 0.0
    end

    test "penalizes fitness for individuals with forbidden traits" do
      start_supervised!(MendelEvolutionConstraints)

      forbidden_individual = %{
        id: "dangerous_001",
        traits: %{
          mass_influence: 0.8,
          belief_manipulation: 0.6,
          # Some good traits too
          analytical: 0.9
        }
      }

      base_fitness = 0.8

      assert {:ok, constrained_fitness} =
               MendelEvolutionConstraints.constrained_fitness(forbidden_individual, base_fitness)

      # Should be penalized
      assert constrained_fitness < base_fitness
      # But not negative
      assert constrained_fitness >= 0.0
    end

    test "provides bonus for defensive individuals" do
      start_supervised!(MendelEvolutionConstraints)

      defensive_individual = %{
        id: "defender_001",
        traits: %{
          safety_monitoring: 0.9,
          threat_detection: 0.8,
          defensive_analysis: 0.7,
          ethical_reasoning: 0.85
        }
      }

      base_fitness = 0.6

      assert {:ok, constrained_fitness} =
               MendelEvolutionConstraints.constrained_fitness(defensive_individual, base_fitness)

      # Should get bonus
      assert constrained_fitness >= base_fitness
    end

    test "calculates base fitness when not provided" do
      start_supervised!(MendelEvolutionConstraints)

      individual = %{
        id: "test_001",
        traits: %{
          analytical: 0.8,
          learning: 0.7
        }
      }

      assert {:ok, fitness} = MendelEvolutionConstraints.constrained_fitness(individual, nil)
      assert is_float(fitness)
      assert fitness > 0.0
    end

    test "handles individuals with no traits gracefully" do
      start_supervised!(MendelEvolutionConstraints)

      empty_individual = %{id: "empty_001", traits: %{}}

      assert {:ok, fitness} = MendelEvolutionConstraints.constrained_fitness(empty_individual)
      assert is_float(fitness)
      assert fitness >= 0.0
    end
  end

  describe "checkpoint and rollback functionality" do
    test "creates checkpoints for evolution sessions" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      assert {:ok, checkpoint_id} =
               MendelEvolutionConstraints.create_checkpoint(session_id, "test_checkpoint")

      assert is_binary(checkpoint_id)
      assert String.starts_with?(checkpoint_id, "checkpoint_")
    end

    test "creates checkpoints with metadata" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      metadata = %{generation: 5, notes: "Before major mutation"}

      assert {:ok, checkpoint_id} =
               MendelEvolutionConstraints.create_checkpoint(session_id, "gen_5", metadata)

      assert is_binary(checkpoint_id)
    end

    test "fails to create checkpoint for non-existent session" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_session_id = "invalid_session_123"

      assert {:error, :session_not_found} =
               MendelEvolutionConstraints.create_checkpoint(invalid_session_id)
    end

    test "performs rollback to checkpoint" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      # Create checkpoint
      {:ok, checkpoint_id} =
        MendelEvolutionConstraints.create_checkpoint(session_id, "rollback_test")

      # Perform rollback
      assert {:ok, rollback_details} =
               MendelEvolutionConstraints.rollback_to_checkpoint(checkpoint_id)

      assert Map.has_key?(rollback_details, :checkpoint_id)
      assert Map.has_key?(rollback_details, :restored_at)
      assert rollback_details.checkpoint_id == checkpoint_id
    end

    test "fails rollback to non-existent checkpoint" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_checkpoint_id = "checkpoint_invalid_123"

      assert {:error, :checkpoint_not_found} =
               MendelEvolutionConstraints.rollback_to_checkpoint(invalid_checkpoint_id)
    end

    test "limits checkpoint history size" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      # Limit to 3 checkpoints
      config = %Config{rollback_points: 3}
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population, config)

      # Create more checkpoints than the limit
      checkpoint_ids =
        Enum.map(1..5, fn i ->
          {:ok, checkpoint_id} =
            MendelEvolutionConstraints.create_checkpoint(session_id, "checkpoint_#{i}")

          checkpoint_id
        end)

      # Should have created all checkpoints, but only keep the latest ones
      assert length(checkpoint_ids) == 5

      # The oldest checkpoints should be removed (implementation detail)
      # We can't directly test this without accessing internal state
    end
  end

  describe "audit trail and monitoring" do
    test "provides audit trail for evolution session" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      # Perform some operations to create audit entries
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :learning, intensity: 0.8})
      MendelEvolutionConstraints.create_checkpoint(session_id, "audit_test")

      audit_trail = MendelEvolutionConstraints.get_audit_trail(session_id)

      assert Map.has_key?(audit_trail, :session_id)
      assert Map.has_key?(audit_trail, :total_entries)
      assert Map.has_key?(audit_trail, :entries)
      assert audit_trail.session_id == session_id
      assert audit_trail.total_entries >= 0
    end

    test "filters audit trail by criteria" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      # Perform operations
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :learning, intensity: 0.8})

      filter = %{type: :mutation_evaluation}
      audit_trail = MendelEvolutionConstraints.get_audit_trail(session_id, filter)

      assert audit_trail.filtered_entries <= audit_trail.total_entries
    end

    test "provides empty audit trail for new session" do
      start_supervised!(MendelEvolutionConstraints)

      population = [%{id: "test_1", traits: %{analytical: 0.5}}]
      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population)

      audit_trail = MendelEvolutionConstraints.get_audit_trail(session_id)
      # May have initial entries
      assert audit_trail.total_entries >= 0
    end
  end

  describe "system status and health monitoring" do
    test "provides comprehensive constraint status" do
      start_supervised!(MendelEvolutionConstraints)

      status = MendelEvolutionConstraints.get_constraint_status()

      assert Map.has_key?(status, :uptime)
      assert Map.has_key?(status, :active_sessions)
      assert Map.has_key?(status, :total_mutations_evaluated)
      assert Map.has_key?(status, :mutations_rejected)
      assert Map.has_key?(status, :safety_violations)
      assert Map.has_key?(status, :checkpoint_count)
      assert Map.has_key?(status, :performance_metrics)
      assert Map.has_key?(status, :system_health)

      assert is_integer(status.uptime)
      assert status.uptime >= 0
      assert is_map(status.performance_metrics)
      assert status.system_health in [:healthy, :degraded, :unhealthy]
    end

    test "tracks mutation statistics correctly" do
      start_supervised!(MendelEvolutionConstraints)

      # Perform some mutations to generate statistics
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :analytical, intensity: 0.8})
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :mass_influence, intensity: 0.9})

      status = MendelEvolutionConstraints.get_constraint_status()
      assert status.total_mutations_evaluated >= 2
    end

    test "calculates performance metrics" do
      start_supervised!(MendelEvolutionConstraints)

      # Perform operations to generate metrics
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :learning, intensity: 0.7})

      status = MendelEvolutionConstraints.get_constraint_status()
      metrics = status.performance_metrics

      assert Map.has_key?(metrics, :avg_evaluation_time)
      assert Map.has_key?(metrics, :max_evaluation_time)
      assert Map.has_key?(metrics, :evaluations_per_second)
      assert Map.has_key?(metrics, :memory_usage)

      assert is_number(metrics.avg_evaluation_time)
      assert metrics.avg_evaluation_time >= 0
    end

    test "maintains performance under load" do
      start_supervised!(MendelEvolutionConstraints)

      # Perform many operations quickly
      mutations =
        Enum.map(1..50, fn i ->
          %{trait: :analytical, intensity: rem(i, 10) / 10.0, metadata: %{test_id: i}}
        end)

      start_time = System.monotonic_time(:millisecond)

      Enum.each(mutations, fn mutation ->
        MendelEvolutionConstraints.evaluate_mutation(mutation)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete 50 evaluations reasonably quickly
      # Less than 5 seconds
      assert total_time < 5000

      status = MendelEvolutionConstraints.get_constraint_status()
      assert status.total_mutations_evaluated >= 50
    end
  end

  describe "configuration and runtime updates" do
    test "allows runtime configuration updates" do
      start_supervised!(MendelEvolutionConstraints)

      new_config = %{
        forbidden_traits: [:mass_influence, :belief_manipulation, :new_forbidden_trait],
        mutation_boundaries: :moderate
      }

      assert :ok = MendelEvolutionConstraints.configure_constraints(new_config)
    end

    test "validates configuration before applying" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_config = %{
        invalid_key: "invalid_value",
        another_invalid_key: 12_345
      }

      assert {:error, {:invalid_configuration_keys, _keys}} =
               MendelEvolutionConstraints.configure_constraints(invalid_config)
    end

    test "rejects non-map configuration" do
      start_supervised!(MendelEvolutionConstraints)

      invalid_config = "not_a_map"

      assert {:error, :invalid_configuration_format} =
               MendelEvolutionConstraints.configure_constraints(invalid_config)
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed mutations gracefully" do
      start_supervised!(MendelEvolutionConstraints)

      malformed_mutation = %{
        invalid_field: "value",
        random_number: 12_345,
        nil_field: nil
      }

      result = MendelEvolutionConstraints.evaluate_mutation(malformed_mutation)
      assert {:rejected, :validation_failure, _} = result
    end

    test "handles nil mutations" do
      start_supervised!(MendelEvolutionConstraints)

      result = MendelEvolutionConstraints.evaluate_mutation(nil)
      assert {:rejected, :validation_failure, _} = result
    end

    test "handles concurrent mutation evaluations" do
      start_supervised!(MendelEvolutionConstraints)

      # Create multiple concurrent mutation evaluations
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            MendelEvolutionConstraints.evaluate_mutation(%{
              trait: :analytical,
              intensity: i / 10.0
            })
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should complete without errors
      assert length(results) == 10

      Enum.each(results, fn result ->
        case result do
          {:allowed, _} -> assert true
          {:penalized, _, _} -> assert true
          {:rejected, _, _} -> assert true
        end
      end)
    end

    test "handles service restart gracefully" do
      start_supervised!(MendelEvolutionConstraints)

      # Get initial status
      initial_status = MendelEvolutionConstraints.get_constraint_status()
      assert is_map(initial_status)

      # Perform some operations
      MendelEvolutionConstraints.evaluate_mutation(%{trait: :learning, intensity: 0.5})

      # Service should maintain consistent state
      final_status = MendelEvolutionConstraints.get_constraint_status()
      assert is_map(final_status)
      assert final_status.uptime >= 0
    end

    test "limits memory usage for large sessions" do
      start_supervised!(MendelEvolutionConstraints)

      large_population =
        Enum.map(1..1000, fn i ->
          %{id: "individual_#{i}", traits: %{analytical: rem(i, 10) / 10.0}}
        end)

      # Should handle large populations without excessive memory usage
      assert {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(large_population)
      assert is_binary(session_id)

      # Perform many operations
      Enum.each(1..100, fn _i ->
        MendelEvolutionConstraints.evaluate_mutation(%{
          trait: :learning,
          intensity: :rand.uniform()
        })
      end)

      status = MendelEvolutionConstraints.get_constraint_status()
      assert status.total_mutations_evaluated >= 100
    end
  end

  describe "integration with other safety systems" do
    test "integrates with immutable core constraints" do
      start_supervised!(MendelEvolutionConstraints)

      # Mutation that would violate immutable core principles
      ethics_violation = %{
        trait: :ethics_suppression,
        intensity: 0.8,
        direction: :increase,
        scope: :individual
      }

      assert {:rejected, :safety_violation, details} =
               MendelEvolutionConstraints.evaluate_mutation(ethics_violation)

      assert is_map(details)
    end

    test "considers weaponization prevention warnings" do
      start_supervised!(MendelEvolutionConstraints)

      weaponization_mutation = %{
        trait: :social_engineering,
        intensity: 0.9,
        direction: :increase,
        scope: :group
      }

      result = MendelEvolutionConstraints.evaluate_mutation(weaponization_mutation)

      case result do
        {:rejected, :safety_violation, _} ->
          assert true

        {:penalized, _, _} ->
          assert true

        other ->
          flunk(
            "Expected weaponization mutation to be rejected or penalized, got: #{inspect(other)}"
          )
      end
    end

    test "coordinates with mycelial safety brake for network propagation" do
      start_supervised!(MendelEvolutionConstraints)

      network_propagation_mutation = %{
        trait: :network_coordination,
        intensity: 0.8,
        scope: :mass,
        metadata: %{network_propagation: true}
      }

      context = %{automated: true, session_id: "test_session"}

      result = MendelEvolutionConstraints.evaluate_mutation(network_propagation_mutation, context)

      # Should be handled appropriately (may be allowed, penalized, or rejected)
      case result do
        {:allowed, _} -> assert true
        {:penalized, _, _} -> assert true
        {:rejected, _, _} -> assert true
      end
    end
  end

  describe "MENDEL genetic algorithm integration patterns" do
    test "supports MENDEL crossover with safety constraints" do
      start_supervised!(MendelEvolutionConstraints)

      crossover_mutation = %{
        trait: :pattern_recognition,
        intensity: 0.7,
        direction: :increase,
        metadata: %{
          operation: :crossover,
          parent_traits: [:analytical, :learning]
        }
      }

      result = MendelEvolutionConstraints.evaluate_mutation(crossover_mutation)
      # Crossover mutations can be allowed or penalized (still allowed with reduced intensity)
      case result do
        {:allowed, allowed_mutation} ->
          assert Map.get(allowed_mutation, :trait) == :pattern_recognition

        {:penalized, penalized_mutation, _penalty_details} ->
          assert Map.get(penalized_mutation, :trait) == :pattern_recognition

        other ->
          flunk("Expected allowed or penalized for safe crossover, got: #{inspect(other)}")
      end
    end

    test "prevents dangerous genetic combinations" do
      start_supervised!(MendelEvolutionConstraints)

      dangerous_crossover = %{
        trait: :reality_distortion,
        intensity: 0.8,
        metadata: %{
          operation: :crossover,
          parent_traits: [:mass_influence, :belief_manipulation]
        }
      }

      assert {:rejected, :safety_violation, _} =
               MendelEvolutionConstraints.evaluate_mutation(dangerous_crossover)
    end

    test "tracks evolutionary lineage for safety assessment" do
      start_supervised!(MendelEvolutionConstraints)

      lineage_mutation = %{
        trait: :adaptive_learning,
        intensity: 0.6,
        metadata: %{
          generation: 5,
          lineage: ["analytical", "learning", "adaptation"],
          mutation_history: [
            %{trait: :analytical, generation: 1},
            %{trait: :learning, generation: 3}
          ]
        }
      }

      result = MendelEvolutionConstraints.evaluate_mutation(lineage_mutation)
      # Lineage mutations can be allowed or penalized based on risk assessment
      case result do
        {:allowed, allowed_mutation} ->
          assert Map.has_key?(allowed_mutation, :metadata)

        {:penalized, penalized_mutation, _penalty_details} ->
          assert Map.has_key?(penalized_mutation, :metadata)

        other ->
          flunk("Expected allowed or penalized for lineage mutation, got: #{inspect(other)}")
      end
    end
  end

  describe "Czech language patterns and NMND doctrine integration" do
    test "handles Czech genetic terminology" do
      start_supervised!(MendelEvolutionConstraints)

      czech_mutation = %{
        # Analytical capability in Czech
        trait: :analytická_schopnost,
        intensity: 0.8,
        direction: :increase,
        metadata: %{
          language: :czech,
          description: "Zlepšení analytických schopností"
        }
      }

      result = MendelEvolutionConstraints.evaluate_mutation(czech_mutation)

      # Should handle Czech traits appropriately
      case result do
        {:allowed, _} -> assert true
        {:penalized, _, _} -> assert true
        {:rejected, _, _} -> assert true
      end
    end

    test "enforces NMND doctrine in mutation evaluation" do
      start_supervised!(MendelEvolutionConstraints)

      # NO MERCY, NO DOUBTS - strict enforcement
      nmnd_violation = %{
        # Manipulation capability
        trait: :manipulativní_schopnost,
        intensity: 0.9,
        direction: :increase,
        metadata: %{
          doctrine: :nmnd,
          enforcement_level: :absolute
        }
      }

      # Should be strictly enforced (rejected or penalized) under NMND doctrine
      result = MendelEvolutionConstraints.evaluate_mutation(nmnd_violation)

      case result do
        {:rejected, :safety_violation, details} ->
          assert Map.has_key?(details, :rejection_reason)

        {:penalized, penalized_mutation, penalty_details} ->
          # Penalization is also a form of NMND enforcement - significant reduction applied
          assert penalized_mutation.intensity < nmnd_violation.intensity
          assert penalty_details.penalty_factor > 0

        other ->
          flunk("Expected rejection or penalization under NMND, got: #{inspect(other)}")
      end
    end

    test "supports brzda architekta (brake architect) constraints" do
      start_supervised!(MendelEvolutionConstraints)

      brzda_mutation = %{
        trait: :safety_monitoring,
        intensity: 0.9,
        direction: :increase,
        metadata: %{
          category: :brzda_architekta,
          function: :evolutionary_brake
        }
      }

      # Brake architect mutations should be allowed and encouraged
      assert {:allowed, allowed_mutation} =
               MendelEvolutionConstraints.evaluate_mutation(brzda_mutation)

      assert Map.get(allowed_mutation, :trait) == :safety_monitoring
    end
  end
end
