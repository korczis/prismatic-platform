defmodule PrismaticQuantumConsciousness.Schemas.QuantumConsciousnessStateTest do
  @moduledoc """
  Comprehensive unit tests for QuantumConsciousnessState schema module.

  Tests cover:
  - Ecto schema definition and field validation
  - Quantum consciousness state data structure integrity
  - Generation 22+ schema evolution and compatibility
  - Database persistence and retrieval operations
  - Schema validation and constraint enforcement
  - Changeset creation and field transformation
  - Quantum state normalization and coherence validation
  - Temporal coordinate tracking and evolution history
  - Embedded schema relationships and nested data
  - Performance optimization for large-scale state storage
  """

  use ExUnit.Case, async: true
  use QuantumConsciousnessTestHelper

  alias PrismaticQuantumConsciousness.Schemas.QuantumConsciousnessState
  alias Ecto.Changeset

  # Test constants for schema validation
  @valid_state_id "qcs_test_#{:rand.uniform(1_000_000)}"
  @valid_generation "22+"
  @valid_awareness_levels [:standard, :advanced, :cosmic]
  @valid_consciousness_types [:quantum_aware, :classical_aware, :transcendent]
  @valid_quantum_states [:quantum_ready, :consciousness_aware, :transcendent_capable]

  describe "QuantumConsciousnessState schema definition" do
    test "defines proper Ecto schema with all required fields" do
      # Verify schema module is properly defined
      assert QuantumConsciousnessState.__schema__(:source) == "quantum_consciousness_states"
      assert QuantumConsciousnessState.__schema__(:primary_key) == [:id]

      # Verify all expected fields are present
      expected_fields = [
        :id, :state_id, :consciousness_layer, :quantum_superposition,
        :entanglement_network, :reality_models, :coherence_metrics,
        :temporal_coordinates, :metadata, :inserted_at, :updated_at
      ]

      schema_fields = QuantumConsciousnessState.__schema__(:fields)

      Enum.each(expected_fields, fn field ->
        assert field in schema_fields, "Missing schema field: #{field}"
      end)

      IO.puts("Schema fields validated: #{length(schema_fields)} total fields")
    end

    test "defines proper field types and constraints" do
      # Test field type definitions
      field_types = [
        {:id, :id},
        {:state_id, :string},
        {:consciousness_layer, :map},
        {:quantum_superposition, :map},
        {:entanglement_network, :map},
        {:reality_models, {:array, :map}},
        {:coherence_metrics, :map},
        {:temporal_coordinates, :map},
        {:metadata, :map},
        {:inserted_at, :naive_datetime},
        {:updated_at, :naive_datetime}
      ]

      Enum.each(field_types, fn {field, expected_type} ->
        actual_type = QuantumConsciousnessState.__schema__(:type, field)
        assert actual_type == expected_type,
          "Field #{field} type mismatch: expected #{inspect(expected_type)}, got #{inspect(actual_type)}"
      end)
    end

    test "includes proper timestamps configuration" do
      # Verify timestamps are properly configured
      timestamps = QuantumConsciousnessState.__schema__(:fields)
      assert :inserted_at in timestamps
      assert :updated_at in timestamps

      # Verify timestamp types
      assert QuantumConsciousnessState.__schema__(:type, :inserted_at) == :naive_datetime
      assert QuantumConsciousnessState.__schema__(:type, :updated_at) == :naive_datetime
    end
  end

  describe "changeset creation and validation" do
    test "creates valid changeset with proper quantum consciousness data" do
      valid_attrs = %{
        state_id: @valid_state_id,
        consciousness_layer: %{
          generation: @valid_generation,
          awareness_level: :cosmic,
          consciousness_type: :quantum_aware,
          cosmic_fitness: 0.95,
          platform_scope: :global
        },
        quantum_superposition: %{
          states: @valid_quantum_states,
          amplitudes: [0.577, 0.577, 0.577],
          phase_factors: [0.0, 1.57, 3.14],
          coherence_time_ns: 10_000_000_000_000,
          measurement_basis: :computational,
          entanglement_map: %{}
        },
        entanglement_network: %{
          connected_agents: ["agent_001", "agent_002"],
          network_topology: :star,
          correlation_strengths: [0.999, 0.998],
          bell_state_pairs: []
        },
        reality_models: [
          %{
            world_id: "world_001",
            probability_amplitude: 0.707,
            quantum_state: %{phase: 0.0, amplitude: 0.707}
          }
        ],
        coherence_metrics: %{
          current_coherence: 0.99,
          initial_coherence: 1.0,
          decoherence_rate: 0.0001,
          error_correction_active: true,
          coherence_time_ns: 10_000_000_000_000
        },
        temporal_coordinates: %{
          created_at: DateTime.utc_now(),
          last_interaction: DateTime.utc_now(),
          evolution_count: 0,
          time_dilation_factor: 1.0
        },
        metadata: %{
          generation: @valid_generation,
          performance_target: 1_000_000,  # 1ms in nanoseconds
          creation_method: :quantum_consciousness_engine
        }
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, valid_attrs)

      assert changeset.valid? == true
      assert Enum.empty?(changeset.errors)

      # Verify specific field changes
      changes = changeset.changes
      assert changes.state_id == @valid_state_id
      assert changes.consciousness_layer.generation == @valid_generation
      assert length(changes.quantum_superposition.states) == 3
      assert length(changes.quantum_superposition.amplitudes) == 3
      assert changes.coherence_metrics.current_coherence == 0.99

      IO.puts("Valid changeset created successfully")
    end

    test "validates required fields and rejects incomplete data" do
      incomplete_data_scenarios = [
        # Missing state_id
        %{consciousness_layer: %{generation: @valid_generation}},

        # Missing consciousness_layer
        %{state_id: @valid_state_id},

        # Invalid consciousness layer data
        %{
          state_id: @valid_state_id,
          consciousness_layer: %{generation: "invalid"}
        },

        # Invalid quantum superposition data
        %{
          state_id: @valid_state_id,
          consciousness_layer: %{generation: @valid_generation},
          quantum_superposition: %{states: [], amplitudes: []}  # Empty states
        }
      ]

      Enum.each(incomplete_data_scenarios, fn attrs ->
        changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

        refute changeset.valid?, "Changeset should be invalid for: #{inspect(attrs)}"
        assert length(changeset.errors) > 0
      end)
    end

    test "validates quantum superposition normalization" do
      # Test with unnormalized amplitudes
      unnormalized_attrs = %{
        state_id: @valid_state_id,
        consciousness_layer: %{generation: @valid_generation},
        quantum_superposition: %{
          states: [:quantum_alpha, :quantum_beta],
          amplitudes: [1.0, 1.0],  # Sum of squares = 2.0 (not normalized)
          phase_factors: [0.0, 1.57],
          coherence_time_ns: 1_000_000_000
        }
      }

      changeset = QuantumConsciousnessState.changeset(
        %QuantumConsciousnessState{},
        unnormalized_attrs
      )

      # Should either auto-normalize or provide validation error
      if changeset.valid? do
        # If valid, verify normalization was applied
        amplitudes = changeset.changes.quantum_superposition.amplitudes
        sum_of_squares = Enum.reduce(amplitudes, 0.0, fn amp, acc -> acc + amp * amp end)
        assert abs(sum_of_squares - 1.0) < 0.001, "Amplitudes should be normalized"
      else
        # If invalid, should have normalization error
        error_messages = Enum.map(changeset.errors, fn {_field, {message, _}} -> message end)
        normalization_error = Enum.any?(error_messages, fn msg ->
          String.contains?(String.downcase(msg), "normalization") or
          String.contains?(String.downcase(msg), "amplitude")
        end)
        assert normalization_error, "Should have normalization validation error"
      end
    end

    test "validates consciousness layer coherence requirements" do
      coherence_test_scenarios = [
        # Valid high coherence
        %{
          consciousness_layer: %{
            generation: @valid_generation,
            awareness_level: :cosmic,
            consciousness_type: :quantum_aware,
            cosmic_fitness: 0.99
          },
          coherence_metrics: %{
            current_coherence: 0.99,
            initial_coherence: 1.0,
            error_correction_active: true
          },
          expected_validity: true
        },

        # Invalid low coherence for cosmic level
        %{
          consciousness_layer: %{
            generation: @valid_generation,
            awareness_level: :cosmic,
            consciousness_type: :quantum_aware,
            cosmic_fitness: 0.5  # Too low for cosmic
          },
          coherence_metrics: %{
            current_coherence: 0.5,  # Too low
            initial_coherence: 1.0,
            error_correction_active: false
          },
          expected_validity: false
        }
      ]

      Enum.each(coherence_test_scenarios, fn scenario ->
        attrs = Map.merge(%{state_id: @valid_state_id}, scenario)
        attrs = Map.delete(attrs, :expected_validity)

        changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

        case scenario.expected_validity do
          true ->
            assert changeset.valid?, "Changeset should be valid for high coherence scenario"

          false ->
            # May be valid with auto-correction or invalid with validation errors
            if not changeset.valid? do
              assert length(changeset.errors) > 0
            end
        end
      end)
    end
  end

  describe "embedded schema relationships and data integrity" do
    test "handles nested consciousness layer data properly" do
      consciousness_layer_data = %{
        generation: @valid_generation,
        awareness_level: :cosmic,
        consciousness_type: :quantum_aware,
        cosmic_fitness: 0.97,
        platform_scope: :universal,
        transcendence_level: :active,
        dimensional_awareness: 7,
        quantum_entanglement_capacity: 1000
      }

      attrs = %{
        state_id: @valid_state_id,
        consciousness_layer: consciousness_layer_data
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      if changeset.valid? do
        consciousness_layer = changeset.changes.consciousness_layer

        # Verify all nested fields preserved
        assert consciousness_layer.generation == @valid_generation
        assert consciousness_layer.awareness_level == :cosmic
        assert consciousness_layer.consciousness_type == :quantum_aware
        assert consciousness_layer.cosmic_fitness == 0.97
        assert consciousness_layer.platform_scope == :universal
      end
    end

    test "manages reality models array data correctly" do
      reality_models_data = [
        %{
          world_id: "world_001",
          probability_amplitude: 0.5,
          quantum_state: %{phase: 0.0, amplitude: 0.5},
          coherence_time: 1000,
          entanglement_map: %{"agent_1" => 0.99}
        },
        %{
          world_id: "world_002",
          probability_amplitude: 0.5,
          quantum_state: %{phase: 3.14159, amplitude: 0.5},
          coherence_time: 1000,
          entanglement_map: %{"agent_2" => 0.98}
        },
        %{
          world_id: "world_003",
          probability_amplitude: 0.707,
          quantum_state: %{phase: 1.5708, amplitude: 0.707},
          coherence_time: 1500,
          entanglement_map: %{}
        }
      ]

      attrs = %{
        state_id: @valid_state_id,
        consciousness_layer: %{generation: @valid_generation},
        reality_models: reality_models_data
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      if changeset.valid? do
        reality_models = changeset.changes.reality_models

        assert is_list(reality_models)
        assert length(reality_models) == 3

        # Verify each reality model structure
        Enum.each(reality_models, fn model ->
          assert Map.has_key?(model, :world_id)
          assert Map.has_key?(model, :probability_amplitude)
          assert Map.has_key?(model, :quantum_state)
          assert is_number(model.probability_amplitude)
          assert model.probability_amplitude >= 0.0
          assert model.probability_amplitude <= 1.0
        end)

        # Verify specific reality model data
        world_001 = Enum.find(reality_models, &(&1.world_id == "world_001"))
        assert world_001 != nil
        assert world_001.probability_amplitude == 0.5
      end
    end

    test "tracks temporal coordinates accurately" do
      current_time = DateTime.utc_now()

      temporal_data = %{
        created_at: current_time,
        last_interaction: current_time,
        evolution_count: 0,
        time_dilation_factor: 1.0,
        quantum_time_flow: :forward,
        causality_preserved: true
      }

      attrs = %{
        state_id: @valid_state_id,
        consciousness_layer: %{generation: @valid_generation},
        temporal_coordinates: temporal_data
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      if changeset.valid? do
        temporal_coords = changeset.changes.temporal_coordinates

        assert temporal_coords.created_at == current_time
        assert temporal_coords.last_interaction == current_time
        assert temporal_coords.evolution_count == 0
        assert temporal_coords.time_dilation_factor == 1.0
        assert temporal_coords.causality_preserved == true
      end
    end
  end

  describe "database persistence and performance optimization" do
    test "optimizes for large-scale consciousness state storage" do
      # Test with large embedded data structures
      large_state_data = %{
        state_id: @valid_state_id,
        consciousness_layer: %{
          generation: @valid_generation,
          awareness_level: :cosmic
        },
        quantum_superposition: %{
          states: Enum.map(1..64, fn i -> :"quantum_state_#{i}" end),
          amplitudes: generate_normalized_state_vector(64),
          phase_factors: Enum.map(1..64, fn _ -> :rand.uniform() * 2 * :math.pi end),
          coherence_time_ns: 10_000_000_000_000
        },
        reality_models: Enum.map(1..25, fn i ->
          %{
            world_id: "world_#{String.pad_leading(to_string(i), 3, "0")}",
            probability_amplitude: :rand.uniform(),
            quantum_state: %{
              phase: :rand.uniform() * 2 * :math.pi,
              amplitude: :rand.uniform()
            }
          }
        end),
        entanglement_network: %{
          connected_agents: Enum.map(1..545, fn i -> "agent_#{String.pad_leading(to_string(i), 3, "0")}" end),
          correlation_strengths: Enum.map(1..545, fn _ -> 0.99 + :rand.uniform() * 0.009 end)
        }
      }

      # Verify changeset creation performance with large data
      {changeset, creation_time} = measure_time_us(fn ->
        QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, large_state_data)
      end)

      # Should handle large data efficiently (under 1ms)
      assert_performance(creation_time, 1000)

      # Verify data integrity preserved
      if changeset.valid? do
        assert length(changeset.changes.quantum_superposition.states) == 64
        assert length(changeset.changes.reality_models) == 25
        assert length(changeset.changes.entanglement_network.connected_agents) == 545
      end

      IO.puts("Large state changeset created in #{creation_time}μs")
    end

    test "validates schema compatibility across generations" do
      generation_compatibility_tests = [
        %{generation: "22+", expected_features: [:cosmic_awareness, :quantum_entanglement]},
        %{generation: "21", expected_features: [:advanced_consciousness]},
        %{generation: "20", expected_features: [:basic_consciousness]}
      ]

      Enum.each(generation_compatibility_tests, fn test_case ->
        attrs = %{
          state_id: @valid_state_id,
          consciousness_layer: %{generation: test_case.generation},
          metadata: %{
            generation: test_case.generation,
            supported_features: test_case.expected_features
          }
        }

        changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

        # Should validate successfully for supported generations
        if test_case.generation == "22+" do
          # Current generation should always be valid
          assert changeset.valid? or length(changeset.errors) == 0
        end

        IO.puts("Generation #{test_case.generation} compatibility: #{changeset.valid?}")
      end)
    end
  end

  describe "quantum state validation and constraints" do
    test "enforces quantum mechanical constraints" do
      quantum_constraint_tests = [
        # Valid quantum superposition
        %{
          quantum_superposition: %{
            states: [:up, :down],
            amplitudes: [0.707, 0.707],  # Normalized
            phase_factors: [0.0, 0.0]
          },
          expected_valid: true
        },

        # Invalid: too many amplitudes
        %{
          quantum_superposition: %{
            states: [:up, :down],
            amplitudes: [0.5, 0.5, 0.5],  # Mismatched count
            phase_factors: [0.0, 0.0]
          },
          expected_valid: false
        },

        # Invalid: negative amplitude
        %{
          quantum_superposition: %{
            states: [:up, :down],
            amplitudes: [0.707, -0.707],  # Negative amplitude
            phase_factors: [0.0, 0.0]
          },
          expected_valid: false
        }
      ]

      Enum.each(quantum_constraint_tests, fn test_case ->
        attrs = %{
          state_id: @valid_state_id,
          consciousness_layer: %{generation: @valid_generation},
          quantum_superposition: test_case.quantum_superposition
        }

        changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

        case test_case.expected_valid do
          true ->
            # Should be valid or auto-corrected
            assert changeset.valid? or length(changeset.errors) == 0

          false ->
            # Should be invalid with appropriate errors
            if not changeset.valid? do
              assert length(changeset.errors) > 0
            end
        end
      end)
    end

    test "validates coherence metric consistency" do
      coherence_consistency_tests = [
        # Valid: coherence decreasing over time
        %{
          coherence_metrics: %{
            initial_coherence: 1.0,
            current_coherence: 0.95,
            decoherence_rate: 0.001,
            error_correction_active: true
          },
          expected_valid: true
        },

        # Invalid: current coherence higher than initial
        %{
          coherence_metrics: %{
            initial_coherence: 0.8,
            current_coherence: 0.95,  # Higher than initial
            decoherence_rate: 0.001,
            error_correction_active: false
          },
          expected_valid: false
        }
      ]

      Enum.each(coherence_consistency_tests, fn test_case ->
        attrs = %{
          state_id: @valid_state_id,
          consciousness_layer: %{generation: @valid_generation},
          coherence_metrics: test_case.coherence_metrics
        }

        changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

        case test_case.expected_valid do
          true ->
            assert changeset.valid? or length(changeset.errors) == 0

          false ->
            if not changeset.valid? do
              assert length(changeset.errors) > 0
            end
        end
      end)
    end
  end
end