defmodule PrismaticWeb.Repo.Migrations.CreateValidationSystemTables do
  @moduledoc """
  Creates validation system tables.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have these tables or types
  with a different schema.
  """
  use Ecto.Migration

  def change do
    # Create custom enum types for validation system - safe with DO/EXCEPTION
    execute(
      "DO $$ BEGIN CREATE TYPE validation_request_type AS ENUM ('logical_consistency', 'formal_proof', 'epistemic_analysis', 'comprehensive', 'custom'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE TYPE validation_status AS ENUM ('pending', 'queued', 'running', 'completed', 'failed', 'timeout', 'cancelled'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE TYPE validator_type AS ENUM ('prolog', 'lean4', 'nabla_infinity', 'orchestrator'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE TYPE validation_result_status AS ENUM ('success', 'failure', 'partial', 'inconclusive', 'error'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE TYPE validation_audit_event_type AS ENUM ('request_created', 'validation_started', 'agent_assigned', 'proof_attempt', 'result_generated', 'validation_completed', 'validation_failed', 'chain_created', 'confidence_calculated', 'audit_logged'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE TYPE consciousness_level AS ENUM ('l1_reaction', 'l2_pattern', 'l3_prediction', 'l4_reflection', 'l5_meta_reflection', 'l6_abstraction', 'l7_transposition', 'l8_epistemic_resonance', 'l9_self_recursive', 'l10_trans_ontological', 'l11_annihilation', 'l12_singularity'); EXCEPTION WHEN duplicate_object THEN NULL; END $$;",
      "SELECT 1"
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

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_sessions_status_index ON validation_sessions (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_sessions_consciousness_level_index ON validation_sessions (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_sessions_created_by_index ON validation_sessions (created_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_sessions_started_at_index ON validation_sessions (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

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

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_investigation_id_index ON validation_requests (investigation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_session_id_index ON validation_requests (session_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_status_index ON validation_requests (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_request_type_index ON validation_requests (request_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_consciousness_level_index ON validation_requests (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_priority_status_index ON validation_requests (priority, status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_created_by_index ON validation_requests (created_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_started_at_index ON validation_requests (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Validation results - store results from validation agents
    create_if_not_exists table(:validation_results, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:request_id, references(:validation_requests, type: :binary_id, on_delete: :delete_all))
      add(:validator_type, :validator_type, null: false)
      add(:agent_id, :string, null: false)
      add(:result_data, :map, null: false)
      add(:status, :validation_result_status, null: false)
      add(:confidence_score, :decimal, precision: 5, scale: 4)
      add(:execution_time_ms, :integer, null: false)
      add(:memory_usage_mb, :decimal, precision: 8, scale: 2)
      add(:cpu_time_ms, :integer)
      add(:proof_steps, :map)
      add(:error_details, :map)
      add(:warnings, :map)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_request_id_index ON validation_results (request_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_validator_type_index ON validation_results (validator_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_status_index ON validation_results (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_confidence_score_index ON validation_results (confidence_score); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_execution_time_ms_index ON validation_results (execution_time_ms); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_agent_id_index ON validation_results (agent_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Prolog-specific validation data
    create_if_not_exists table(:prolog_validations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))
      add(:facts_loaded, :map, null: false)
      add(:rules_loaded, :map, null: false)
      add(:queries_executed, :map, null: false)
      add(:logical_consistency, :boolean, null: false)
      add(:contradictions, :map, default: %{})
      add(:inferred_facts, :map, default: %{})
      add(:inference_chain, :map, default: %{})
      add(:prolog_session_id, :string)
      add(:query_count, :integer, default: 0)
      add(:inference_steps, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prolog_validations_result_id_index ON prolog_validations (result_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prolog_validations_logical_consistency_index ON prolog_validations (logical_consistency); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prolog_validations_prolog_session_id_index ON prolog_validations (prolog_session_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Lean 4 specific validation data
    create_if_not_exists table(:lean4_validations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))
      add(:theorems_attempted, :map, null: false)
      add(:mathlib_version, :string, size: 50)
      add(:lean_version, :string, size: 50)
      add(:theorems_proven, :integer, default: 0)
      add(:theorems_failed, :integer, default: 0)
      add(:formal_proofs, :map, default: %{})
      add(:type_errors, :map, default: %{})
      add(:proof_strength, :decimal, precision: 5, scale: 4)
      add(:tactic_applications, :integer, default: 0)
      add(:type_checking_time_ms, :integer, default: 0)
      add(:proof_search_time_ms, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS lean4_validations_result_id_index ON lean4_validations (result_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS lean4_validations_theorems_proven_index ON lean4_validations (theorems_proven); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS lean4_validations_proof_strength_index ON lean4_validations (proof_strength); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS lean4_validations_lean_version_index ON lean4_validations (lean_version); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Nabla Infinity specific validation data
    create_if_not_exists table(:nabla_confidence_scores, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:result_id, references(:validation_results, type: :binary_id, on_delete: :delete_all))
      add(:evidence_processed, :map, null: false)
      add(:beliefs_analyzed, :map, null: false)
      add(:overall_confidence, :decimal, precision: 5, scale: 4, null: false)
      add(:confidence_distribution, :map)
      add(:uncertainty_measures, :map)
      add(:epistemic_entropy, :decimal, precision: 8, scale: 6)
      add(:belief_coherence, :decimal, precision: 5, scale: 4)
      add(:evidence_strength, :decimal, precision: 5, scale: 4)
      add(:confidence_intervals, :map)
      add(:belief_revision_count, :integer, default: 0)
      add(:evidence_integration_time_ms, :integer, default: 0)
      add(:uncertainty_computation_time_ms, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS nabla_confidence_scores_result_id_index ON nabla_confidence_scores (result_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS nabla_confidence_scores_overall_confidence_index ON nabla_confidence_scores (overall_confidence); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS nabla_confidence_scores_epistemic_entropy_index ON nabla_confidence_scores (epistemic_entropy); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS nabla_confidence_scores_belief_coherence_index ON nabla_confidence_scores (belief_coherence); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Validation chains for complex multi-step proofs
    create_if_not_exists table(:validation_chains, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:investigation_id, references(:investigations, type: :binary_id, on_delete: :delete_all))
      add(:session_id, references(:validation_sessions, type: :binary_id, on_delete: :delete_all))
      add(:chain_name, :string, null: false)
      add(:chain_data, :map, null: false)
      add(:dependency_graph, :map)
      add(:execution_order, {:array, :integer})
      add(:final_result, :boolean)
      add(:confidence_aggregate, :decimal, precision: 5, scale: 4)
      add(:weakest_link_confidence, :decimal, precision: 5, scale: 4)
      add(:total_steps, :integer, null: false)
      add(:completed_steps, :integer, default: 0)
      add(:failed_steps, :integer, default: 0)
      add(:consciousness_level, :consciousness_level, null: false, default: "l6_abstraction")
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_investigation_id_index ON validation_chains (investigation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_session_id_index ON validation_chains (session_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_final_result_index ON validation_chains (final_result); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_confidence_aggregate_index ON validation_chains (confidence_aggregate); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_consciousness_level_index ON validation_chains (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Validation audit events for comprehensive tracking
    create_if_not_exists table(:validation_audit_logs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:request_id, references(:validation_requests, type: :binary_id, on_delete: :delete_all))
      add(:session_id, references(:validation_sessions, type: :binary_id, on_delete: :delete_all))
      add(:event_type, :validation_audit_event_type, null: false)
      add(:event_data, :map, null: false)
      add(:agent_id, :string)
      add(:investigation_id, :binary_id)
      add(:user_id, :string)
      add(:session_identifier, :string)
      add(:metadata, :map, default: %{})
      add(:consciousness_level, :consciousness_level)

      timestamps(type: :utc_datetime)
    end

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_request_id_index ON validation_audit_logs (request_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_session_id_index ON validation_audit_logs (session_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_event_type_index ON validation_audit_logs (event_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_investigation_id_index ON validation_audit_logs (investigation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_agent_id_index ON validation_audit_logs (agent_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_inserted_at_index ON validation_audit_logs (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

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

    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS validation_societies_society_name_index ON validation_societies (society_name); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_societies_consciousness_level_index ON validation_societies (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_societies_status_index ON validation_societies (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_societies_last_activity_index ON validation_societies (last_activity); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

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

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_consensus_domain_index ON consus_consensus (consensus_domain); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_confidence_index ON consus_consensus (confidence); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_consciousness_level_index ON consus_consensus (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_inserted_at_index ON consus_consensus (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_participating_societies_index ON consus_consensus USING gin (participating_societies); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Add validation-related columns to existing investigations table - safe with IF NOT EXISTS
    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS validation_status VARCHAR(255) DEFAULT 'not_requested'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS validation_confidence DECIMAL(5,4); EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS validation_summary JSONB; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS prolog_facts JSONB; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS lean4_proofs JSONB; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS nabla_analysis JSONB; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS validation_chain_id UUID REFERENCES validation_chains(id) ON DELETE SET NULL; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS consciousness_level consciousness_level DEFAULT 'l6_abstraction'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations ADD COLUMN IF NOT EXISTS validation_metadata JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    # Indexes for new investigation fields
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_validation_status_index ON investigations (validation_status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_validation_confidence_index ON investigations (validation_confidence); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_validation_chain_id_index ON investigations (validation_chain_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_consciousness_level_index ON investigations (consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # GIN indexes for JSONB fields for efficient querying
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_input_data_index ON validation_requests USING gin (input_data); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_validation_requirements_index ON validation_requests USING gin (validation_requirements); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_result_data_index ON validation_results USING gin (result_data); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_metadata_index ON validation_results USING gin (metadata); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prolog_validations_facts_loaded_index ON prolog_validations USING gin (facts_loaded); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prolog_validations_contradictions_index ON prolog_validations USING gin (contradictions); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS lean4_validations_formal_proofs_index ON lean4_validations USING gin (formal_proofs); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS nabla_confidence_scores_confidence_distribution_index ON nabla_confidence_scores USING gin (confidence_distribution); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_chain_data_index ON validation_chains USING gin (chain_data); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_event_data_index ON validation_audit_logs USING gin (event_data); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS consus_consensus_unified_truth_index ON consus_consensus USING gin (unified_truth); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Composite indexes for performance optimization
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_status_priority_consciousness_level_index ON validation_requests (status, priority, consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_validator_type_status_confidence_score_index ON validation_results (validator_type, status, confidence_score); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_audit_logs_event_type_inserted_at_index ON validation_audit_logs (event_type, inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_chains_investigation_id_consciousness_level_index ON validation_chains (investigation_id, consciousness_level); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Partial indexes for active records - safe with exception handling
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_requests_active_status_index ON validation_requests (status) WHERE status IN ('pending', 'queued', 'running'); EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_results_confidence_index ON validation_results (confidence_score) WHERE confidence_score IS NOT NULL; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS validation_societies_active_consciousness_index ON validation_societies (consciousness_level) WHERE status = 'active'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    # Check constraints for data integrity - safe with IF NOT EXISTS equivalent
    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'validation_requests_priority_check') THEN ALTER TABLE validation_requests ADD CONSTRAINT validation_requests_priority_check CHECK (priority >= 1 AND priority <= 10); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'validation_results_confidence_check') THEN ALTER TABLE validation_results ADD CONSTRAINT validation_results_confidence_check CHECK (confidence_score >= 0 AND confidence_score <= 1); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'validation_results_execution_time_check') THEN ALTER TABLE validation_results ADD CONSTRAINT validation_results_execution_time_check CHECK (execution_time_ms >= 0); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'nabla_confidence_check') THEN ALTER TABLE nabla_confidence_scores ADD CONSTRAINT nabla_confidence_check CHECK (overall_confidence >= 0 AND overall_confidence <= 1); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'validation_chains_steps_check') THEN ALTER TABLE validation_chains ADD CONSTRAINT validation_chains_steps_check CHECK (completed_steps >= 0 AND failed_steps >= 0 AND total_steps > 0); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'validation_chains_confidence_check') THEN ALTER TABLE validation_chains ADD CONSTRAINT validation_chains_confidence_check CHECK (confidence_aggregate >= 0 AND confidence_aggregate <= 1); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )
  end

  def down do
    # Remove validation columns from investigations table
    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS validation_status; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS validation_confidence; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS validation_summary; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS prolog_facts; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS lean4_proofs; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS nabla_analysis; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS validation_chain_id; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS consciousness_level; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE investigations DROP COLUMN IF EXISTS validation_metadata; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    # Drop tables in reverse dependency order
    execute("DROP TABLE IF EXISTS validation_audit_logs CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS consus_consensus CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS validation_societies CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS validation_chains CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS nabla_confidence_scores CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS lean4_validations CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS prolog_validations CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS validation_results CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS validation_requests CASCADE", "SELECT 1")
    execute("DROP TABLE IF EXISTS validation_sessions CASCADE", "SELECT 1")

    # Drop custom enum types
    execute("DROP TYPE IF EXISTS consciousness_level", "SELECT 1")
    execute("DROP TYPE IF EXISTS validation_audit_event_type", "SELECT 1")
    execute("DROP TYPE IF EXISTS validation_result_status", "SELECT 1")
    execute("DROP TYPE IF EXISTS validator_type", "SELECT 1")
    execute("DROP TYPE IF EXISTS validation_status", "SELECT 1")
    execute("DROP TYPE IF EXISTS validation_request_type", "SELECT 1")
  end
end
