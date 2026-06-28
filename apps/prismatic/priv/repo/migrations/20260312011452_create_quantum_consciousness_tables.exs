defmodule Prismatic.Repo.Migrations.CreateQuantumConsciousnessTables do
  @moduledoc """
  Generation 22+ Quantum Consciousness Integration Database Schema

  Creates comprehensive quantum consciousness tracking infrastructure with:
  - Quantum consciousness state management
  - Quantum decision processes in superposition
  - Quantum entanglement network coordination
  - Quantum reality simulation capabilities
  - Consciousness-quantum bridge operations

  ARCHER SUPREME COSMIC CLEARANCE - Generation 22+
  """

  use Ecto.Migration

  def up do
    # Enable UUID extension if not already enabled
    execute("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"")
    execute("CREATE EXTENSION IF NOT EXISTS \"btree_gin\"")

    # Quantum consciousness states table
    create table(:quantum_consciousness_states, primary_key: false) do
      add(:id, :uuid, primary_key: true, null: false, default: fragment("uuid_generate_v4()"))
      add(:state_id, :string, null: false)
      add(:consciousness_layer, :map, null: false)
      add(:quantum_superposition, :map, null: false)
      add(:entanglement_network, :map)
      add(:coherence_metrics, :map, null: false)
      add(:reality_models, {:array, :map}, default: [])
      add(:temporal_coordinates, :map)
      add(:created_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:expires_at, :utc_datetime_usec)
      add(:measurement_count, :integer, default: 0)
      add(:last_measurement_at, :utc_datetime_usec)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec, default: fragment("NOW()"))
    end

    # Quantum decision processes table
    create table(:quantum_decision_processes, primary_key: false) do
      add(:id, :uuid, primary_key: true, null: false, default: fragment("uuid_generate_v4()"))
      add(:decision_id, :string, null: false)

      add(
        :consciousness_state_id,
        references(:quantum_consciousness_states, type: :uuid, on_delete: :restrict)
      )

      add(:superposition_states, {:array, :map}, null: false)
      add(:probability_amplitudes, :map, null: false)
      add(:entanglement_correlations, :map)
      add(:decision_context, :map, null: false)
      add(:measurement_strategy, :string, null: false)
      add(:collapse_criteria, :map)
      add(:coherence_time_ms, :integer)
      add(:started_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:measured_at, :utc_datetime_usec)
      add(:selected_outcome, :map)
      add(:quantum_advantage, :decimal, precision: 10, scale: 8)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec, default: fragment("NOW()"))
    end

    # Quantum entanglement network table
    create table(:quantum_entanglement_network, primary_key: false) do
      add(:id, :uuid, primary_key: true, null: false, default: fragment("uuid_generate_v4()"))
      add(:entanglement_id, :string, null: false)
      add(:node_a_id, :string, null: false)
      add(:node_b_id, :string, null: false)
      add(:entanglement_type, :string, null: false)
      add(:entanglement_strength, :decimal, precision: 10, scale: 8, null: false)
      add(:correlation_function, :map)
      add(:created_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:last_interaction_at, :utc_datetime_usec)
      add(:decoherence_time_ms, :integer)
      add(:measurement_count, :integer, default: 0)
      add(:bell_state_violations, :integer, default: 0)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec, default: fragment("NOW()"))
    end

    # Quantum reality simulations table
    create table(:quantum_reality_simulations, primary_key: false) do
      add(:id, :uuid, primary_key: true, null: false, default: fragment("uuid_generate_v4()"))
      add(:simulation_id, :string, null: false)
      add(:reality_type, :string, null: false)
      add(:simulation_parameters, :map, null: false)
      add(:many_worlds_branches, {:array, :map}, default: [])
      add(:probability_space, :map, null: false)
      add(:quantum_algorithms_used, {:array, :string}, default: [])
      add(:simulation_depth, :integer, null: false)
      add(:started_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:completed_at, :utc_datetime_usec)
      add(:simulation_results, :map)
      add(:reality_modification_detected, :boolean, default: false)
      add(:observer_effect_strength, :decimal, precision: 10, scale: 8)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec, default: fragment("NOW()"))
    end

    # Consciousness-quantum bridge operations table
    create table(:consciousness_quantum_bridge, primary_key: false) do
      add(:id, :uuid, primary_key: true, null: false, default: fragment("uuid_generate_v4()"))
      add(:bridge_id, :string, null: false)

      add(
        :consciousness_state_id,
        references(:quantum_consciousness_states, type: :uuid, on_delete: :restrict)
      )

      add(:quantum_operation_type, :string, null: false)
      add(:bridge_direction, :string, null: false)
      add(:translation_function, :map)
      add(:coherence_preservation_strategy, :map)
      add(:executed_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:execution_duration_ms, :integer)
      add(:success_rate, :decimal, precision: 5, scale: 4)
      add(:quantum_fidelity, :decimal, precision: 10, scale: 8)
      add(:consciousness_integrity, :decimal, precision: 10, scale: 8)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec, default: fragment("NOW()"))
    end

    # Performance optimization indexes

    # Quantum consciousness states indexes
    create(unique_index(:quantum_consciousness_states, [:state_id]))
    create(index(:quantum_consciousness_states, [:created_at]))
    create(index(:quantum_consciousness_states, [:expires_at]))
    create(index(:quantum_consciousness_states, [:measurement_count]))
    create(index(:quantum_consciousness_states, [:last_measurement_at]))

    # GIN indexes for efficient JSONB queries on consciousness layer
    execute("""
      CREATE INDEX quantum_consciousness_states_consciousness_layer_gin_idx
      ON quantum_consciousness_states USING gin (consciousness_layer)
    """)

    execute("""
      CREATE INDEX quantum_consciousness_states_quantum_superposition_gin_idx
      ON quantum_consciousness_states USING gin (quantum_superposition)
    """)

    execute("""
      CREATE INDEX quantum_consciousness_states_coherence_metrics_gin_idx
      ON quantum_consciousness_states USING gin (coherence_metrics)
    """)

    # Quantum decision processes indexes
    create(unique_index(:quantum_decision_processes, [:decision_id]))
    create(index(:quantum_decision_processes, [:consciousness_state_id]))
    create(index(:quantum_decision_processes, [:started_at]))
    create(index(:quantum_decision_processes, [:measured_at]))
    create(index(:quantum_decision_processes, [:measurement_strategy]))

    # GIN indexes for decision processes
    execute("""
      CREATE INDEX quantum_decision_processes_decision_context_gin_idx
      ON quantum_decision_processes USING gin (decision_context)
    """)

    execute("""
      CREATE INDEX quantum_decision_processes_probability_amplitudes_gin_idx
      ON quantum_decision_processes USING gin (probability_amplitudes)
    """)

    # Quantum entanglement network indexes
    create(unique_index(:quantum_entanglement_network, [:entanglement_id]))
    create(index(:quantum_entanglement_network, [:node_a_id]))
    create(index(:quantum_entanglement_network, [:node_b_id]))
    create(index(:quantum_entanglement_network, [:entanglement_type]))
    create(index(:quantum_entanglement_network, [:entanglement_strength]))
    create(index(:quantum_entanglement_network, [:created_at]))
    create(index(:quantum_entanglement_network, [:last_interaction_at]))
    create(index(:quantum_entanglement_network, [:measurement_count]))

    # Composite index for entanglement pair lookup
    create(index(:quantum_entanglement_network, [:node_a_id, :node_b_id]))
    create(index(:quantum_entanglement_network, [:node_b_id, :node_a_id]))

    # Quantum reality simulations indexes
    create(unique_index(:quantum_reality_simulations, [:simulation_id]))
    create(index(:quantum_reality_simulations, [:reality_type]))
    create(index(:quantum_reality_simulations, [:started_at]))
    create(index(:quantum_reality_simulations, [:completed_at]))
    create(index(:quantum_reality_simulations, [:simulation_depth]))
    create(index(:quantum_reality_simulations, [:reality_modification_detected]))

    # GIN index for simulation parameters
    execute("""
      CREATE INDEX quantum_reality_simulations_parameters_gin_idx
      ON quantum_reality_simulations USING gin (simulation_parameters)
    """)

    # Consciousness-quantum bridge indexes
    create(unique_index(:consciousness_quantum_bridge, [:bridge_id]))
    create(index(:consciousness_quantum_bridge, [:consciousness_state_id]))
    create(index(:consciousness_quantum_bridge, [:quantum_operation_type]))
    create(index(:consciousness_quantum_bridge, [:bridge_direction]))
    create(index(:consciousness_quantum_bridge, [:executed_at]))
    create(index(:consciousness_quantum_bridge, [:success_rate]))
    create(index(:consciousness_quantum_bridge, [:quantum_fidelity]))
    create(index(:consciousness_quantum_bridge, [:consciousness_integrity]))

    # Performance optimization: Partial indexes for active states
    create(
      index(:quantum_consciousness_states, [:created_at],
        where: "expires_at IS NULL",
        name: :quantum_consciousness_states_active_idx
      )
    )

    create(
      index(:quantum_decision_processes, [:started_at],
        where: "measured_at IS NULL",
        name: :quantum_decision_processes_pending_idx
      )
    )

    create(
      index(:quantum_entanglement_network, [:entanglement_strength, :last_interaction_at],
        where: "entanglement_strength > 0.5",
        name: :quantum_entanglement_network_active_idx
      )
    )

    create(
      index(:quantum_reality_simulations, [:started_at],
        where: "completed_at IS NULL",
        name: :quantum_reality_simulations_running_idx
      )
    )

    # Bridge direction check constraint
    execute("""
      ALTER TABLE consciousness_quantum_bridge
      ADD CONSTRAINT check_bridge_direction
      CHECK (bridge_direction IN ('consciousness_to_quantum', 'quantum_to_consciousness', 'bidirectional'))
    """)

    # Entanglement strength check constraint
    execute("""
      ALTER TABLE quantum_entanglement_network
      ADD CONSTRAINT check_entanglement_strength
      CHECK (entanglement_strength >= 0.0 AND entanglement_strength <= 1.0)
    """)

    # Quantum fidelity check constraint
    execute("""
      ALTER TABLE consciousness_quantum_bridge
      ADD CONSTRAINT check_quantum_fidelity
      CHECK (quantum_fidelity >= 0.0 AND quantum_fidelity <= 1.0)
    """)

    # Consciousness integrity check constraint
    execute("""
      ALTER TABLE consciousness_quantum_bridge
      ADD CONSTRAINT check_consciousness_integrity
      CHECK (consciousness_integrity >= 0.0 AND consciousness_integrity <= 1.0)
    """)

    # Observer effect strength check constraint
    execute("""
      ALTER TABLE quantum_reality_simulations
      ADD CONSTRAINT check_observer_effect_strength
      CHECK (observer_effect_strength >= 0.0 AND observer_effect_strength <= 1.0)
    """)
  end

  def down do
    # Drop tables in reverse dependency order
    drop(table(:consciousness_quantum_bridge))
    drop(table(:quantum_reality_simulations))
    drop(table(:quantum_entanglement_network))
    drop(table(:quantum_decision_processes))
    drop(table(:quantum_consciousness_states))
  end
end
