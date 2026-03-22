# TACH:EXEMPT - Regression test for atom/string key validation fix
defmodule PrismaticQuantumConsciousness.Schemas.QuantumConsciousnessStateTest do
  @moduledoc """
  Regression tests for QuantumConsciousnessState changeset validation.

  Bug: Validators matched string keys ("states", "current_coherence") but
  data was created with atom keys (:states, :current_coherence), causing
  changeset to always fail with validation errors.
  """

  use ExUnit.Case, async: true

  alias PrismaticQuantumConsciousness.Schemas.QuantumConsciousnessState

  describe "validate_quantum_superposition/1 (regression)" do
    test "accepts atom keys for states and amplitudes" do
      attrs = %{
        state_id: "test_state_1",
        quantum_superposition: %{
          states: [:quantum_ready, :consciousness_aware],
          amplitudes: [0.707, 0.707],
          entanglement_map: %{},
          coherence_time_ns: 1_000_000,
          measurement_basis: :computational,
          phase_factors: [0.0]
        },
        coherence_metrics: %{
          current_coherence: 0.95,
          initial_coherence: 1.0,
          coherence_time_ns: 0,
          decoherence_rate: 0.001,
          error_correction_active: true
        },
        entanglement_network: %{},
        reality_models: [],
        consciousness_layer: %{},
        temporal_coordinates: %{}
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      refute Keyword.has_key?(changeset.errors, :quantum_superposition),
             "quantum_superposition should accept atom keys, got: #{inspect(changeset.errors)}"
    end

    test "accepts string keys for states and amplitudes" do
      attrs = %{
        state_id: "test_state_2",
        quantum_superposition: %{
          "states" => [:ready],
          "amplitudes" => [1.0],
          "entanglement_map" => %{},
          "coherence_time_ns" => 1_000_000,
          "measurement_basis" => "computational",
          "phase_factors" => [0.0]
        },
        coherence_metrics: %{
          "current_coherence" => 0.99,
          "initial_coherence" => 1.0
        },
        entanglement_network: %{},
        reality_models: [],
        consciousness_layer: %{},
        temporal_coordinates: %{}
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      refute Keyword.has_key?(changeset.errors, :quantum_superposition),
             "quantum_superposition should accept string keys"
    end
  end

  describe "validate_coherence_metrics/1 (regression)" do
    test "accepts atom key current_coherence" do
      attrs = %{
        state_id: "test_coherence_1",
        quantum_superposition: %{
          states: [:ready],
          amplitudes: [1.0]
        },
        coherence_metrics: %{
          current_coherence: 0.85,
          initial_coherence: 1.0,
          decoherence_rate: 0.001
        },
        entanglement_network: %{},
        reality_models: [],
        consciousness_layer: %{},
        temporal_coordinates: %{}
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      refute Keyword.has_key?(changeset.errors, :coherence_metrics),
             "coherence_metrics should accept atom key :current_coherence"
    end

    test "accepts string key current_coherence" do
      attrs = %{
        state_id: "test_coherence_2",
        quantum_superposition: %{
          "states" => [:ready],
          "amplitudes" => [1.0]
        },
        coherence_metrics: %{
          "current_coherence" => 0.95
        },
        entanglement_network: %{},
        reality_models: [],
        consciousness_layer: %{},
        temporal_coordinates: %{}
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)

      refute Keyword.has_key?(changeset.errors, :coherence_metrics),
             "coherence_metrics should accept string key 'current_coherence'"
    end

    test "rejects coherence outside 0-1 range" do
      attrs = %{
        state_id: "test_coherence_invalid",
        quantum_superposition: %{states: [:ready], amplitudes: [1.0]},
        coherence_metrics: %{current_coherence: 1.5},
        entanglement_network: %{},
        reality_models: [],
        consciousness_layer: %{},
        temporal_coordinates: %{}
      }

      changeset = QuantumConsciousnessState.changeset(%QuantumConsciousnessState{}, attrs)
      assert Keyword.has_key?(changeset.errors, :coherence_metrics)
    end
  end
end
