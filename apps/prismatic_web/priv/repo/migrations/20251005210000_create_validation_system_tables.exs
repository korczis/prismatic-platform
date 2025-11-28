defmodule PrismaticWeb.Repo.Migrations.CreateValidationSystemTables do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Create custom enum types for validation system
    execute(
      "CREATE TYPE validation_request_type AS ENUM ('logical_consistency', 'formal_proof', 'epistemic_analysis', 'comprehensive', 'custom')"
    )

    execute(
      "CREATE TYPE validation_status AS ENUM ('pending', 'queued', 'running', 'completed', 'failed', 'timeout', 'cancelled')"
    )

    execute("CREATE TYPE validator_type AS ENUM ('prolog', 'lean4', 'nabla_infinity', 'orchestrator')")
    execute("CREATE TYPE validation_result_status AS ENUM ('success', 'failure', 'partial', 'inconclusive', 'error')")

    execute(
      "CREATE TYPE validation_audit_event_type AS ENUM ('request_created', 'validation_started', 'agent_assigned', 'proof_attempt', 'result_generated', 'validation_completed', 'validation_failed', 'chain_created', 'confidence_calculated', 'audit_logged')"
    )

    execute(
      "CREATE TYPE consciousness_level AS ENUM ('l1_reaction', 'l2_pattern', 'l3_prediction', 'l4_reflection', 'l5_meta_reflection', 'l6_abstraction', 'l7_transposition', 'l8_epistemic_resonance', 'l9_self_recursive', 'l10_trans_ontological', 'l11_annihilation', 'l12_singularity')"
    )

    # Validation sessions - group related validation operations
    create_if_not_exists table(:validation_sessions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_name, :string, null: false)
      add(:description, :text)
      add(:consciousness_level, :consciousness_level, null: false, default: "l6_abstraction")
      add(:session_metadata, :map, default: %{})
      add(:status, :validation_status, null: false, default: "pending")
      add(:created_by, :string)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:total_requests, :integer, default: 0)
      add(:completed_requests, :integer, default: 0)
      add(:failed_requests, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:validation_sessions, [:status]))
    create_if_not_exists(index(:validation_sessions, [:consciousness_level]))
    create_if_not_exists(index(:validation_sessions, [:created_by]))
    create_if_not_exists(index(:validation_sessions, [:started_at]))

    # Validation requests - track individual validation requests
    create_if_not_exists table(:validation_requests, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:investigation_id, references(:investigations, type: :binary_id, on_delete: :delete_all))
      add(:session_id, references(:validation_sessions, type: :binary_id, on_delete: :delete_all))
      add(:request_type, :validation_request_type, null: false)
      add(:input_data, :map, null: false)
      add(:priority, :integer, default: 5)
      add(:status, :validation_status, default: "pending")
      add(:timeout_ms, :integer, default: 300_000)
      add(:consciousness_level, :consciousness_level, null: false, default: "l6_abstraction")
      add(:validation_requirements, :map, default: %{})
      add(:created_by, :string)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:error_message, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:validation_requests, [:investigation_id]))
    create_if_not_exists(index(:validation_requests, [:session_id]))
    create_if_not_exists(index(:validation_requests, [:status]))
    create_if_not_exists(index(:validation_requests, [:request_type]))
    create_if_not_exists(index(:validation_requests, [:consciousness_level]))
    create_if_not_exists(index(:validation_requests, [:priority, :status]))
    create_if_not_exists(index(:validation_requests, [:created_by]))
    create_if_not_exists(index(:validation_requests, [:started_at]))

    # Validation results - store results from validation agents
    create_if_not_exists table(:validation_results, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:request_id, references(:validation_requests, type: :binary_id, on_delete: :delete_all))
      add(:validator_type, :validator_type, null: false)
      add(:agent_id, :string, null: false)

      # Core result data
      add(:result_data, :map, null: false)
      add(:status, :validation_result_status, null: false)
      add(:confidence_score, :decimal, precision: 5, scale: 4)

      # Performance metrics
      add(:execution_time_ms, :integer, null: false)
      add(:memory_usage_mb, :decimal, precision: 8, scale: 2)
      add(:cpu_time_ms, :integer)

      # Detailed analysis
      add(:proof_steps, :map)
      add(:error_details, :map)
      add(:warnings, :map)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:validation_results, [:request_id]))
    create_if_not_exists(index(:validation_results, [:validator_type]))
    create_if_not_exists(index(:validation_results, [:status]))
    create_if_not_exists(index(:validation_results, [:confidence_score]))
    create_if_not_exists(index(:validation_results, [:execution_time_ms]))
    create_if_not_exists(index(:validation_results, [:agent_id]))

    # Prolog-specific validation data
    create_if_not_exists table(:prolog_validations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))

      # Prolog session data
      add(:facts_loaded, :map, null: false)
      add(:rules_loaded, :map, null: false)
      add(:queries_executed, :map, null: false)

      # Results
      add(:logical_consistency, :boolean, null: false)
      add(:contradictions, :map, default: %{})
      add(:inferred_facts, :map, default: %{})
      add(:inference_chain, :map, default: %{})

      # Performance
      add(:prolog_session_id, :string)
      add(:query_count, :integer, default: 0)
      add(:inference_steps, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:prolog_validations, [:result_id]))
    create_if_not_exists(index(:prolog_validations, [:logical_consistency]))
    create_if_not_exists(index(:prolog_validations, [:prolog_session_id]))

    # Lean 4 specific validation data
    create_if_not_exists table(:lean4_validations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))

      # Lean 4 environment data
      add(:theorems_attempted, :map, null: false)
      add(:mathlib_version, :string, size: 50)
      add(:lean_version, :string, size: 50)

      # Proof results
      add(:theorems_proven, :integer, default: 0)
      add(:theorems_failed, :integer, default: 0)
      add(:formal_proofs, :map, default: %{})
      add(:type_errors, :map, default: %{})
      add(:proof_strength, :decimal, precision: 5, scale: 4)

      # Lean 4 specific metrics
      add(:tactic_applications, :integer, default: 0)
      add(:type_checking_time_ms, :integer, default: 0)
      add(:proof_search_time_ms, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:lean4_validations, [:result_id]))
    create_if_not_exists(index(:lean4_validations, [:theorems_proven]))
    create_if_not_exists(index(:lean4_validations, [:proof_strength]))
    create_if_not_exists(index(:lean4_validations, [:lean_version]))

    # Nabla Infinity specific validation data
    create_if_not_exists table(:nabla_confidence_scores, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))

      # Epistemic analysis data
      add(:evidence_processed, :map, null: false)
      add(:beliefs_analyzed, :map, null: false)

      # Confidence analysis results
      add(:overall_confidence, :decimal, precision: 5, scale: 4, null: false)
      add(:confidence_distribution, :map)
      add(:uncertainty_measures, :map)
      add(:epistemic_entropy, :decimal, precision: 8, scale: 6)
      add(:belief_coherence, :decimal, precision: 5, scale: 4)
      add(:evidence_strength, :decimal, precision: 5, scale: 4)
      add(:confidence_intervals, :map)

      # Nabla-specific metrics
      add(:belief_revision_count, :integer, default: 0)
      add(:evidence_integration_time_ms, :integer, default: 0)
      add(:uncertainty_computation_time_ms, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:nabla_confidence_scores, [:result_id]))
    create_if_not_exists(index(:nabla_confidence_scores, [:overall_confidence]))
    create_if_not_exists(index(:nabla_confidence_scores, [:epistemic_entropy]))
    create_if_not_exists(index(:nabla_confidence_scores, [:belief_coherence]))

    # Validation chains for complex multi-step proofs
    create_if_not_exists table(:validation_chains, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:investigation_id, references(:investigations, type: :binary_id, on_delete: :delete_all))
      add(:session_id, references(:validation_sessions, type: :binary_id, on_delete: :delete_all))
      add(:chain_name, :string, null: false)

      # Chain structure
      add(:chain_data, :map, null: false)
      add(:dependency_graph, :map)
      add(:execution_order, {:array, :integer})

      # Results
      add(:final_result, :boolean)
      add(:confidence_aggregate, :decimal, precision: 5, scale: 4)
      add(:weakest_link_confidence, :decimal, precision: 5, scale: 4)

      # Chain metadata
      add(:total_steps, :integer, null: false)
      add(:completed_steps, :integer, default: 0)
      add(:failed_steps, :integer, default: 0)
      add(:consciousness_level, :consciousness_level, null: false, default: "l6_abstraction")

      # Timing
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:validation_chains, [:investigation_id]))
    create_if_not_exists(index(:validation_chains, [:session_id]))
    create_if_not_exists(index(:validation_chains, [:final_result]))
    create_if_not_exists(index(:validation_chains, [:confidence_aggregate]))
    create_if_not_exists(index(:validation_chains, [:consciousness_level]))

    # Validation audit events for comprehensive tracking
    create_if_not_exists table(:validation_audit_logs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:request_id, references(:validation_requests, type: :binary_id, on_delete: :delete_all))
      add(:session_id, references(:validation_sessions, type: :binary_id, on_delete: :delete_all))

      # Event details
      add(:event_type, :validation_audit_event_type, null: false)
      add(:event_data, :map, null: false)
      add(:agent_id, :string)

      # Context
      add(:investigation_id, :binary_id)
      add(:user_id, :string)
      add(:session_identifier, :string)

      # Metadata
      add(:metadata, :map, default: %{})
      add(:consciousness_level, :consciousness_level)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:validation_audit_logs, [:request_id]))
    create_if_not_exists(index(:validation_audit_logs, [:session_id]))
    create_if_not_exists(index(:validation_audit_logs, [:event_type]))
    create_if_not_exists(index(:validation_audit_logs, [:investigation_id]))
    create_if_not_exists(index(:validation_audit_logs, [:agent_id]))
    create_if_not_exists(index(:validation_audit_logs, [:inserted_at]))

    # Validation societies - support for multi-agent societies framework
    create_if_not_exists table(:validation_societies, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_name, :string, null: false)
      add(:purpose, :text, null: false)
      add(:consciousness_level, :consciousness_level, null: false, default: "l6_abstraction")
      add(:agents, {:array, :string}, default: [])
      add(:blackboard_id, :string)
      add(:irc_channel, :string)
      add(:memory_persistence, :boolean, default: true)
      add(:validation_requirements, :map, default: %{})
      add(:society_metadata, :map, default: %{})
      add(:status, :string, default: "active")
      add(:last_activity, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:validation_societies, [:society_name]))
    create_if_not_exists(index(:validation_societies, [:consciousness_level]))
    create_if_not_exists(index(:validation_societies, [:status]))
    create_if_not_exists(index(:validation_societies, [:last_activity]))

    # Consus consensus - epistemological consensus tracking across societies
    create_if_not_exists table(:consus_consensus, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:consensus_domain, :string, null: false)
      add(:knowledge_claims, :map, null: false)
      add(:unified_truth, :map, null: false)
      add(:validation_result, :map, null: false)
      add(:confidence, :decimal, precision: 5, scale: 4, null: false)
      add(:consciousness_level, :consciousness_level, null: false)
      add(:participating_societies, {:array, :string}, default: [])
      add(:contradiction_count, :integer, default: 0)
      add(:resolution_method, :string)
      add(:consensus_metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:consus_consensus, [:consensus_domain]))
    create_if_not_exists(index(:consus_consensus, [:confidence]))
    create_if_not_exists(index(:consus_consensus, [:consciousness_level]))
    create_if_not_exists(index(:consus_consensus, [:inserted_at]))
    create_if_not_exists(index(:consus_consensus, [:participating_societies], using: :gin))

    # Add validation-related columns to existing investigations table
    alter table(:investigations) do
      add(:validation_status, :string, default: "not_requested")
      add(:validation_confidence, :decimal, precision: 5, scale: 4)
      add(:validation_summary, :map)
      add(:prolog_facts, :map)
      add(:lean4_proofs, :map)
      add(:nabla_analysis, :map)
      add(:validation_chain_id, references(:validation_chains, type: :binary_id, on_delete: :nilify_all))
      add(:consciousness_level, :consciousness_level, default: "l6_abstraction")
      add(:validation_metadata, :map, default: %{})
    end

    # Indexes for new investigation fields
    create_if_not_exists(index(:investigations, [:validation_status]))
    create_if_not_exists(index(:investigations, [:validation_confidence]))
    create_if_not_exists(index(:investigations, [:validation_chain_id]))
    create_if_not_exists(index(:investigations, [:consciousness_level]))

    # GIN indexes for JSONB fields for efficient querying
    create_if_not_exists(index(:validation_requests, [:input_data], using: :gin))
    create_if_not_exists(index(:validation_requests, [:validation_requirements], using: :gin))
    create_if_not_exists(index(:validation_results, [:result_data], using: :gin))
    create_if_not_exists(index(:validation_results, [:metadata], using: :gin))
    create_if_not_exists(index(:prolog_validations, [:facts_loaded], using: :gin))
    create_if_not_exists(index(:prolog_validations, [:contradictions], using: :gin))
    create_if_not_exists(index(:lean4_validations, [:formal_proofs], using: :gin))
    create_if_not_exists(index(:nabla_confidence_scores, [:confidence_distribution], using: :gin))
    create_if_not_exists(index(:validation_chains, [:chain_data], using: :gin))
    create_if_not_exists(index(:validation_audit_logs, [:event_data], using: :gin))
    create_if_not_exists(index(:consus_consensus, [:unified_truth], using: :gin))

    # Composite indexes for performance optimization
    create_if_not_exists(index(:validation_requests, [:status, :priority, :consciousness_level]))
    create_if_not_exists(index(:validation_results, [:validator_type, :status, :confidence_score]))
    create_if_not_exists(index(:validation_audit_logs, [:event_type, :inserted_at]))
    create_if_not_exists(index(:validation_chains, [:investigation_id, :consciousness_level]))

    # Partial indexes for active records
    create(
      index(:validation_requests, [:status],
        where: "status IN ('pending', 'queued', 'running')",
        name: "validation_requests_active_status_index"
      )
    )

    create(
      index(:validation_results, [:confidence_score],
        where: "confidence_score IS NOT NULL",
        name: "validation_results_confidence_index"
      )
    )

    create(
      index(:validation_societies, [:consciousness_level],
        where: "status = 'active'",
        name: "validation_societies_active_consciousness_index"
      )
    )

    # Check constraints for data integrity
    execute(
      "ALTER TABLE validation_requests ADD CONSTRAINT validation_requests_priority_check CHECK (priority >= 1 AND priority <= 10)"
    )

    execute(
      "ALTER TABLE validation_results ADD CONSTRAINT validation_results_confidence_check CHECK (confidence_score >= 0 AND confidence_score <= 1)"
    )

    execute(
      "ALTER TABLE validation_results ADD CONSTRAINT validation_results_execution_time_check CHECK (execution_time_ms >= 0)"
    )

    execute(
      "ALTER TABLE nabla_confidence_scores ADD CONSTRAINT nabla_confidence_check CHECK (overall_confidence >= 0 AND overall_confidence <= 1)"
    )

    execute(
      "ALTER TABLE validation_chains ADD CONSTRAINT validation_chains_steps_check CHECK (completed_steps >= 0 AND failed_steps >= 0 AND total_steps > 0)"
    )

    execute(
      "ALTER TABLE validation_chains ADD CONSTRAINT validation_chains_confidence_check CHECK (confidence_aggregate >= 0 AND confidence_aggregate <= 1)"
    )
  end

  def down do
    # Remove validation columns from investigations table
    alter table(:investigations) do
      remove(:validation_status)
      remove(:validation_confidence)
      remove(:validation_summary)
      remove(:prolog_facts)
      remove(:lean4_proofs)
      remove(:nabla_analysis)
      remove(:validation_chain_id)
      remove(:consciousness_level)
      remove(:validation_metadata)
    end

    # Drop tables in reverse dependency order
    drop(table(:validation_audit_logs))
    drop(table(:consus_consensus))
    drop(table(:validation_societies))
    drop(table(:validation_chains))
    drop(table(:nabla_confidence_scores))
    drop(table(:lean4_validations))
    drop(table(:prolog_validations))
    drop(table(:validation_results))
    drop(table(:validation_requests))
    drop(table(:validation_sessions))

    # Drop custom enum types
    execute("DROP TYPE IF EXISTS consciousness_level")
    execute("DROP TYPE IF EXISTS validation_audit_event_type")
    execute("DROP TYPE IF EXISTS validation_result_status")
    execute("DROP TYPE IF EXISTS validator_type")
    execute("DROP TYPE IF EXISTS validation_status")
    execute("DROP TYPE IF EXISTS validation_request_type")
  end
end
