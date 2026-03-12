defmodule Prismatic.Repo.Migrations.CreateQuantumSecurityTables do
  @moduledoc """
  Migration for Generation 21 Quantum Security Foundation database schema.

  Creates comprehensive tracking tables for quantum-resistant cryptographic
  operations, threat intelligence, and autonomous security evolution.
  """

  use Ecto.Migration

  def up do
    # Enable UUID extension for PostgreSQL
    execute "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""

    # Quantum security events tracking
    create table(:quantum_security_events, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :event_type, :string, null: false, comment: "Type of quantum security event"
      add :algorithm_from, :string, comment: "Source algorithm for transitions"
      add :algorithm_to, :string, comment: "Target algorithm for transitions"
      add :threat_level, :integer, comment: "Threat level (1-10)"
      add :transition_status, :string, comment: "Transition status"
      add :security_proof, :jsonb, comment: "Mathematical security proof data"
      add :executed_at, :timestamptz, null: false, default: fragment("NOW()")
      add :metadata, :jsonb, comment: "Additional event metadata"

      timestamps(type: :timestamptz)
    end

    create index(:quantum_security_events, [:event_type])
    create index(:quantum_security_events, [:executed_at])
    create index(:quantum_security_events, [:threat_level])
    create index(:quantum_security_events, [:transition_status])
    create index(:quantum_security_events, :metadata, using: :gin)

    # Quantum algorithms registry
    create table(:quantum_algorithms, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :algorithm_name, :string, null: false, comment: "NIST post-quantum algorithm name"
      add :algorithm_type, :string, null: false, comment: "signature, encryption, or key_exchange"
      add :quantum_resistance_level, :integer, null: false, comment: "Quantum security bits"
      add :performance_metrics, :jsonb, comment: "Performance benchmark data"
      add :security_level, :integer, null: false, comment: "NIST security level (1, 3, 5)"
      add :is_active, :boolean, default: false, comment: "Currently active algorithm"
      add :deprecated_at, :timestamptz, comment: "When algorithm was deprecated"
      add :metadata, :jsonb, comment: "Algorithm-specific metadata"

      timestamps(type: :timestamptz)
    end

    create unique_index(:quantum_algorithms, [:algorithm_name, :algorithm_type])
    create index(:quantum_algorithms, [:algorithm_type])
    create index(:quantum_algorithms, [:quantum_resistance_level])
    create index(:quantum_algorithms, [:security_level])
    create index(:quantum_algorithms, [:is_active])
    create index(:quantum_algorithms, :performance_metrics, using: :gin)

    # Quantum threat intelligence
    create table(:quantum_threat_intelligence, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :threat_source, :string, null: false, comment: "Source of threat intelligence"
      add :threat_level, :integer, null: false, comment: "Threat level (1-10)"
      add :quantum_capability_estimate, :jsonb, comment: "Estimated quantum computing capabilities"
      add :algorithm_vulnerabilities, :jsonb, comment: "Known algorithm vulnerabilities"
      add :detected_at, :timestamptz, null: false, default: fragment("NOW()")
      add :response_actions, :jsonb, comment: "Recommended response actions"
      add :metadata, :jsonb, comment: "Additional threat intelligence"

      timestamps(type: :timestamptz)
    end

    create index(:quantum_threat_intelligence, [:threat_source])
    create index(:quantum_threat_intelligence, [:threat_level])
    create index(:quantum_threat_intelligence, [:detected_at])
    create index(:quantum_threat_intelligence, :quantum_capability_estimate, using: :gin)
    create index(:quantum_threat_intelligence, :algorithm_vulnerabilities, using: :gin)

    # Quantum cryptographic transitions
    create table(:quantum_crypto_transitions, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :transition_id, :string, null: false, comment: "Unique transition identifier"
      add :transition_type, :string, null: false, comment: "emergency, standard, or gradual"
      add :source_algorithms, :jsonb, null: false, comment: "Source algorithms being replaced"
      add :target_algorithms, :jsonb, null: false, comment: "Target algorithms being deployed"
      add :transition_status, :string, null: false, comment: "Current transition status"
      add :current_phase, :string, comment: "Current transition phase"
      add :started_at, :timestamptz, null: false, default: fragment("NOW()")
      add :completed_at, :timestamptz, comment: "When transition completed"
      add :performance_impact, :decimal, precision: 5, scale: 4, comment: "Performance impact percentage"
      add :security_improvement, :decimal, precision: 5, scale: 4, comment: "Security improvement factor"
      add :rollback_triggered, :boolean, default: false, comment: "Whether rollback was triggered"
      add :rollback_reason, :string, comment: "Reason for rollback if triggered"
      add :metadata, :jsonb, comment: "Transition-specific metadata"

      timestamps(type: :timestamptz)
    end

    create unique_index(:quantum_crypto_transitions, [:transition_id])
    create index(:quantum_crypto_transitions, [:transition_type])
    create index(:quantum_crypto_transitions, [:transition_status])
    create index(:quantum_crypto_transitions, [:started_at])
    create index(:quantum_crypto_transitions, [:completed_at])
    create index(:quantum_crypto_transitions, [:rollback_triggered])

    # Quantum authentication sessions
    create table(:quantum_auth_sessions, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :session_id, :string, null: false, comment: "Unique session identifier"
      add :user_id, :string, null: false, comment: "Authenticated user identifier"
      add :algorithm_used, :string, null: false, comment: "Quantum algorithm used for authentication"
      add :security_level, :integer, null: false, comment: "Security level achieved"
      add :quantum_safe, :boolean, null: false, default: true, comment: "Whether session is quantum-safe"
      add :auth_method, :string, null: false, comment: "Authentication method used"
      add :session_keypair_hash, :string, comment: "Hash of session keypair for verification"
      add :created_at, :timestamptz, null: false, default: fragment("NOW()")
      add :expires_at, :timestamptz, null: false, comment: "Session expiration time"
      add :last_activity, :timestamptz, comment: "Last session activity"
      add :revoked_at, :timestamptz, comment: "When session was revoked"
      add :metadata, :jsonb, comment: "Session-specific metadata"
    end

    create unique_index(:quantum_auth_sessions, [:session_id])
    create index(:quantum_auth_sessions, [:user_id])
    create index(:quantum_auth_sessions, [:algorithm_used])
    create index(:quantum_auth_sessions, [:quantum_safe])
    create index(:quantum_auth_sessions, [:expires_at])
    create index(:quantum_auth_sessions, [:revoked_at])

    # Quantum authentication tokens
    create table(:quantum_auth_tokens, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :token_id, :string, null: false, comment: "Unique token identifier"
      add :user_id, :string, null: false, comment: "Token owner user identifier"
      add :algorithm_used, :string, null: false, comment: "Quantum algorithm used for signing"
      add :security_level, :integer, null: false, comment: "Security level achieved"
      add :token_hash, :string, null: false, comment: "Hash of token for verification"
      add :quantum_signature_hash, :string, comment: "Hash of quantum signature"
      add :classical_signature_hash, :string, comment: "Hash of classical signature for hybrid"
      add :created_at, :timestamptz, null: false, default: fragment("NOW()")
      add :expires_at, :timestamptz, null: false, comment: "Token expiration time"
      add :revoked_at, :timestamptz, comment: "When token was revoked"
      add :metadata, :jsonb, comment: "Token-specific metadata"
    end

    create unique_index(:quantum_auth_tokens, [:token_id])
    create index(:quantum_auth_tokens, [:user_id])
    create index(:quantum_auth_tokens, [:algorithm_used])
    create index(:quantum_auth_tokens, [:expires_at])
    create index(:quantum_auth_tokens, [:revoked_at])

    # Quantum key exchanges
    create table(:quantum_key_exchanges, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :exchange_id, :string, null: false, comment: "Unique key exchange identifier"
      add :user_id, :string, null: false, comment: "User participating in key exchange"
      add :algorithm_used, :string, null: false, comment: "Key exchange algorithm (e.g., Kyber)"
      add :security_level, :integer, null: false, comment: "Key exchange security level"
      add :ciphertext_hash, :string, comment: "Hash of encapsulated ciphertext"
      add :shared_secret_hash, :string, comment: "Hash of derived shared secret"
      add :created_at, :timestamptz, null: false, default: fragment("NOW()")
      add :expires_at, :timestamptz, null: false, comment: "Key exchange expiration"
      add :used_at, :timestamptz, comment: "When shared secret was first used"
      add :metadata, :jsonb, comment: "Key exchange metadata"
    end

    create unique_index(:quantum_key_exchanges, [:exchange_id])
    create index(:quantum_key_exchanges, [:user_id])
    create index(:quantum_key_exchanges, [:algorithm_used])
    create index(:quantum_key_exchanges, [:created_at])
    create index(:quantum_key_exchanges, [:expires_at])

    # Quantum emergency responses
    create table(:quantum_emergency_responses, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :emergency_id, :string, null: false, comment: "Unique emergency identifier"
      add :emergency_type, :string, null: false, comment: "Type of quantum emergency"
      add :threat_level, :integer, null: false, comment: "Emergency threat level (1-10)"
      add :authority_level, :string, null: false, comment: "Authority level activated"
      add :triggered_by, :string, comment: "What triggered the emergency"
      add :response_plan_id, :string, comment: "Emergency response plan used"
      add :actions_executed, :jsonb, comment: "List of response actions executed"
      add :activated_at, :timestamptz, null: false, default: fragment("NOW()")
      add :resolved_at, :timestamptz, comment: "When emergency was resolved"
      add :resolution_status, :string, comment: "How emergency was resolved"
      add :performance_impact, :decimal, precision: 5, scale: 4, comment: "Impact on system performance"
      add :security_improvement, :decimal, precision: 5, scale: 4, comment: "Security improvement achieved"
      add :metadata, :jsonb, comment: "Emergency-specific metadata"

      timestamps(type: :timestamptz)
    end

    create unique_index(:quantum_emergency_responses, [:emergency_id])
    create index(:quantum_emergency_responses, [:emergency_type])
    create index(:quantum_emergency_responses, [:threat_level])
    create index(:quantum_emergency_responses, [:authority_level])
    create index(:quantum_emergency_responses, [:activated_at])
    create index(:quantum_emergency_responses, [:resolved_at])
    create index(:quantum_emergency_responses, :actions_executed, using: :gin)

    # Quantum evolution assessments
    create table(:quantum_evolution_assessments, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :assessment_id, :string, null: false, comment: "Unique assessment identifier"
      add :assessment_type, :string, null: false, comment: "Type of evolution assessment"
      add :trigger_source, :string, comment: "What triggered the assessment"
      add :current_threat_level, :integer, null: false, comment: "Current threat level"
      add :predicted_threat_level, :integer, comment: "Predicted future threat level"
      add :evolution_recommended, :boolean, null: false, comment: "Whether evolution is recommended"
      add :recommended_algorithms, :jsonb, comment: "Algorithms recommended for evolution"
      add :confidence_score, :decimal, precision: 5, scale: 4, comment: "AI confidence in assessment"
      add :threat_timeline_days, :integer, comment: "Predicted days until threat materializes"
      add :performance_impact_estimate, :decimal, precision: 5, scale: 4, comment: "Estimated performance impact"
      add :security_improvement_estimate, :decimal, precision: 5, scale: 4, comment: "Estimated security improvement"
      add :assessed_at, :timestamptz, null: false, default: fragment("NOW()")
      add :evolution_triggered, :boolean, default: false, comment: "Whether evolution was triggered"
      add :metadata, :jsonb, comment: "Assessment-specific metadata"

      timestamps(type: :timestamptz)
    end

    create unique_index(:quantum_evolution_assessments, [:assessment_id])
    create index(:quantum_evolution_assessments, [:assessment_type])
    create index(:quantum_evolution_assessments, [:current_threat_level])
    create index(:quantum_evolution_assessments, [:evolution_recommended])
    create index(:quantum_evolution_assessments, [:assessed_at])
    create index(:quantum_evolution_assessments, [:evolution_triggered])

    # Quantum security metrics (time-series data)
    create table(:quantum_security_metrics, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :metric_type, :string, null: false, comment: "Type of security metric"
      add :metric_value, :decimal, precision: 10, scale: 6, null: false, comment: "Metric value"
      add :unit, :string, comment: "Metric unit (e.g., 'bits', 'ms', 'percentage')"
      add :algorithm_name, :string, comment: "Associated algorithm if applicable"
      add :security_level, :integer, comment: "Associated security level"
      add :measured_at, :timestamptz, null: false, default: fragment("NOW()")
      add :measurement_context, :jsonb, comment: "Context of measurement"
      add :baseline_value, :decimal, precision: 10, scale: 6, comment: "Baseline value for comparison"
      add :threshold_value, :decimal, precision: 10, scale: 6, comment: "Alert threshold value"
      add :metadata, :jsonb, comment: "Metric-specific metadata"
    end

    create index(:quantum_security_metrics, [:metric_type])
    create index(:quantum_security_metrics, [:measured_at])
    create index(:quantum_security_metrics, [:algorithm_name])
    create index(:quantum_security_metrics, [:security_level])

    # Quantum audit log
    create table(:quantum_audit_log, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :audit_id, :string, null: false, comment: "Unique audit entry identifier"
      add :action_type, :string, null: false, comment: "Type of quantum security action"
      add :actor_type, :string, null: false, comment: "Type of actor (user, system, ai)"
      add :actor_id, :string, comment: "Identifier of actor if applicable"
      add :resource_type, :string, comment: "Type of resource affected"
      add :resource_id, :string, comment: "Identifier of resource affected"
      add :algorithm_context, :string, comment: "Quantum algorithm context"
      add :security_level_before, :integer, comment: "Security level before action"
      add :security_level_after, :integer, comment: "Security level after action"
      add :action_successful, :boolean, null: false, comment: "Whether action succeeded"
      add :failure_reason, :string, comment: "Reason for failure if applicable"
      add :executed_at, :timestamptz, null: false, default: fragment("NOW()")
      add :execution_duration_ms, :integer, comment: "Action execution duration in milliseconds"
      add :mathematical_proof_verified, :boolean, comment: "Whether mathematical proof was verified"
      add :metadata, :jsonb, comment: "Action-specific metadata"
    end

    create unique_index(:quantum_audit_log, [:audit_id])
    create index(:quantum_audit_log, [:action_type])
    create index(:quantum_audit_log, [:actor_type])
    create index(:quantum_audit_log, [:actor_id])
    create index(:quantum_audit_log, [:executed_at])
    create index(:quantum_audit_log, [:action_successful])
    create index(:quantum_audit_log, [:algorithm_context])

    # Add constraints for data integrity
    create constraint(:quantum_security_events, :threat_level_range, check: "threat_level >= 1 AND threat_level <= 10")
    create constraint(:quantum_algorithms, :security_level_valid, check: "security_level IN (1, 3, 5)")
    create constraint(:quantum_algorithms, :quantum_resistance_positive, check: "quantum_resistance_level > 0")
    create constraint(:quantum_threat_intelligence, :threat_level_range, check: "threat_level >= 1 AND threat_level <= 10")
    create constraint(:quantum_crypto_transitions, :performance_impact_range, check: "performance_impact >= 0.0 AND performance_impact <= 1.0")
    create constraint(:quantum_auth_sessions, :security_level_positive, check: "security_level > 0")
    create constraint(:quantum_auth_tokens, :security_level_positive, check: "security_level > 0")
    create constraint(:quantum_emergency_responses, :threat_level_range, check: "threat_level >= 1 AND threat_level <= 10")
    create constraint(:quantum_evolution_assessments, :threat_level_range, check: "current_threat_level >= 1 AND current_threat_level <= 10")
    create constraint(:quantum_evolution_assessments, :confidence_range, check: "confidence_score >= 0.0 AND confidence_score <= 1.0")

    # Add comments for tables
    execute """
    COMMENT ON TABLE quantum_security_events IS 'Tracks all quantum security events including algorithm transitions, threat detections, and emergency responses'
    """

    execute """
    COMMENT ON TABLE quantum_algorithms IS 'Registry of available post-quantum cryptographic algorithms with their capabilities and status'
    """

    execute """
    COMMENT ON TABLE quantum_threat_intelligence IS 'Collected threat intelligence regarding quantum computing capabilities and cryptographic vulnerabilities'
    """

    execute """
    COMMENT ON TABLE quantum_crypto_transitions IS 'Tracks cryptographic algorithm transitions including emergency transitions and rollbacks'
    """

    execute """
    COMMENT ON TABLE quantum_auth_sessions IS 'Quantum-safe authentication sessions with post-quantum cryptographic protection'
    """

    execute """
    COMMENT ON TABLE quantum_auth_tokens IS 'Quantum-safe authentication tokens signed with post-quantum digital signature algorithms'
    """

    execute """
    COMMENT ON TABLE quantum_key_exchanges IS 'Post-quantum key exchange operations using algorithms like CRYSTALS-Kyber'
    """

    execute """
    COMMENT ON TABLE quantum_emergency_responses IS 'Emergency responses to quantum threats including ARCHER SUPREME authority activations'
    """

    execute """
    COMMENT ON TABLE quantum_evolution_assessments IS 'AI-driven assessments of quantum threat landscape and evolution recommendations'
    """

    execute """
    COMMENT ON TABLE quantum_security_metrics IS 'Time-series metrics for quantum security system performance and effectiveness'
    """

    execute """
    COMMENT ON TABLE quantum_audit_log IS 'Comprehensive audit log for all quantum security operations with mathematical proof verification'
    """
  end

  def down do
    # Drop tables in reverse order to handle dependencies
    drop table(:quantum_audit_log)
    drop table(:quantum_security_metrics)
    drop table(:quantum_evolution_assessments)
    drop table(:quantum_emergency_responses)
    drop table(:quantum_key_exchanges)
    drop table(:quantum_auth_tokens)
    drop table(:quantum_auth_sessions)
    drop table(:quantum_crypto_transitions)
    drop table(:quantum_threat_intelligence)
    drop table(:quantum_algorithms)
    drop table(:quantum_security_events)
  end
end