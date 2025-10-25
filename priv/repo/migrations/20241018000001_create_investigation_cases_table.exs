defmodule Prismatic.Repo.Migrations.CreateInvestigationCasesTable do
  use Ecto.Migration

  def change do
    create table(:investigation_cases, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, :string, null: false
      add :title, :string, null: false
      add :description, :text
      add :owner, :string, null: false
      add :stakeholders, {:array, :string}, default: []

      # Configuration
      add :ethics_mode, :string, default: "balanced"
      add :disclosure_strategy, :string, default: "tiered"
      add :allowed_sources, {:array, :string}, default: []

      # Lifecycle
      add :status, :string, default: "initialized"
      add :priority, :string, default: "normal"

      # Resource management
      add :quota_ingest_rate_per_min, :integer, default: 50
      add :quota_storage_mb, :integer, default: 2048
      add :quota_cpu_minutes, :integer, default: 1440

      # Time windows
      add :ingest_window_start, :utc_datetime
      add :ingest_window_end, :utc_datetime

      # Retention and archiving
      add :retention_days, :integer, default: 2555
      add :legal_hold, :boolean, default: false

      # Disclosure pipeline configuration
      add :disclosure_pipeline, :map, default: %{
        "regulators" => %{"embargo_days" => 2, "approvals" => ["legal_officer"]},
        "journalists" => %{"embargo_days" => 5, "approvals" => ["senior_analyst"]},
        "public" => %{"embargo_days" => 7, "approvals" => ["disclosure_committee"]}
      }

      # Metrics and monitoring
      add :current_ingest_rate, :float, default: 0.0
      add :storage_used_mb, :float, default: 0.0
      add :cpu_used_minutes, :float, default: 0.0
      add :risk_score, :float, default: 0.0
      add :bias_score, :float, default: 0.0

      # Evidence tracking
      add :evidence_count, :integer, default: 0
      add :evidence_vault_path, :string
      add :evidence_manifest_hash, :string

      # Legal and compliance
      add :legal_signoffs, {:array, :map}, default: []
      add :red_team_reports, {:array, :map}, default: []
      add :compliance_checkpoints, :map, default: %{}

      timestamps()
    end

    create unique_index(:investigation_cases, [:case_id])
    create index(:investigation_cases, [:owner])
    create index(:investigation_cases, [:status])
    create index(:investigation_cases, [:priority])
    create index(:investigation_cases, [:ethics_mode])
    create index(:investigation_cases, [:disclosure_strategy])
    create index(:investigation_cases, [:legal_hold])
    create index(:investigation_cases, [:inserted_at])

    # Create source attachments table
    create table(:investigation_source_attachments, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :template_id, :string, null: false
      add :template_name, :string, null: false
      add :parameters, :map, null: false
      add :overrides, :map, default: %{}
      add :health_status, :string, default: "unknown"
      add :last_probe, :utc_datetime
      add :last_successful_fetch, :utc_datetime
      add :fetch_count, :integer, default: 0
      add :error_count, :integer, default: 0
      add :last_error, :text

      timestamps()
    end

    create index(:investigation_source_attachments, [:case_id])
    create index(:investigation_source_attachments, [:template_id])
    create index(:investigation_source_attachments, [:health_status])
    create unique_index(:investigation_source_attachments, [:case_id, :template_id])

    # Create evidence vault table
    create table(:investigation_evidence_files, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :file_name, :string, null: false
      add :file_path, :string, null: false
      add :file_type, :string
      add :size_bytes, :bigint, null: false
      add :hash_algorithm, :string, default: "sha256"
      add :hash_value, :string, null: false
      add :source_url, :string
      add :source_template_id, :string
      add :verification_status, :string, default: "pending"
      add :verification_timestamp, :utc_datetime
      add :verification_actor, :string
      add :metadata, :map, default: %{}
      add :tags, {:array, :string}, default: []

      timestamps()
    end

    create index(:investigation_evidence_files, [:case_id])
    create index(:investigation_evidence_files, [:hash_value])
    create index(:investigation_evidence_files, [:verification_status])
    create index(:investigation_evidence_files, [:source_template_id])
    create unique_index(:investigation_evidence_files, [:case_id, :hash_value])

    # Create legal signoffs table
    create table(:investigation_legal_signoffs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :signoff_type, :string, null: false  # legal_officer, ethics_review, disclosure_approval
      add :status, :string, null: false        # requested, pending, approved, rejected
      add :approver_id, :string
      add :approver_name, :string
      add :approval_timestamp, :utc_datetime
      add :comment, :text
      add :authorization_token, :string
      add :valid_until, :utc_datetime
      add :superseded_by, references(:investigation_legal_signoffs, type: :binary_id, on_delete: :nilify_all)

      timestamps()
    end

    create index(:investigation_legal_signoffs, [:case_id])
    create index(:investigation_legal_signoffs, [:signoff_type])
    create index(:investigation_legal_signoffs, [:status])
    create index(:investigation_legal_signoffs, [:approver_id])
    create index(:investigation_legal_signoffs, [:approval_timestamp])

    # Create audit log table for immutable compliance tracking
    create table(:investigation_audit_log, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, :string  # Not a foreign key - cases may be archived
      add :event_type, :string, null: false
      add :event_category, :string, null: false  # source_access, legal_action, evidence_handling, etc.
      add :actor_id, :string
      add :actor_type, :string  # user, system, agent
      add :target_resource, :string
      add :action_performed, :string, null: false
      add :request_payload, :map
      add :response_status, :string
      add :compliance_flags, {:array, :string}, default: []
      add :legal_basis, :string
      add :data_classification, :string
      add :retention_class, :string
      add :event_metadata, :map, default: %{}
      add :correlation_id, :string
      add :session_id, :string
      add :ip_address, :inet
      add :user_agent, :string
      add :immutable_hash, :string, null: false
      add :previous_event_hash, :string

      add :event_timestamp, :utc_datetime, null: false
      add :recorded_at, :utc_datetime, default: fragment("NOW()"), null: false
    end

    create index(:investigation_audit_log, [:case_id])
    create index(:investigation_audit_log, [:event_type])
    create index(:investigation_audit_log, [:event_category])
    create index(:investigation_audit_log, [:actor_id])
    create index(:investigation_audit_log, [:event_timestamp])
    create index(:investigation_audit_log, [:correlation_id])
    create index(:investigation_audit_log, [:immutable_hash])

    # Create namespace metrics table for quota tracking
    create table(:investigation_namespace_metrics, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :metric_type, :string, null: false  # ingest_rate, storage, cpu_time, memory
      add :current_value, :float, null: false
      add :quota_limit, :float, null: false
      add :utilization_percentage, :float, null: false
      add :enforcement_action, :string  # allow, throttle, reject, circuit_break
      add :window_start, :utc_datetime, null: false
      add :window_end, :utc_datetime, null: false

      timestamps()
    end

    create index(:investigation_namespace_metrics, [:case_id])
    create index(:investigation_namespace_metrics, [:metric_type])
    create index(:investigation_namespace_metrics, [:window_start])
    create unique_index(:investigation_namespace_metrics, [:case_id, :metric_type, :window_start])

    # Create investigation phases tracking table
    create table(:investigation_phases, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :phase_name, :string, null: false
      add :phase_order, :integer, null: false
      add :status, :string, default: "pending"  # pending, in_progress, completed, failed, skipped
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime
      add :progress_percentage, :float, default: 0.0
      add :agent_assignments, {:array, :string}, default: []
      add :task_queue, :map, default: %{}
      add :results_summary, :map, default: %{}
      add :error_details, :text
      add :quality_score, :float
      add :review_required, :boolean, default: false
      add :reviewer_id, :string
      add :review_timestamp, :utc_datetime
      add :review_notes, :text

      timestamps()
    end

    create index(:investigation_phases, [:case_id])
    create index(:investigation_phases, [:phase_name])
    create index(:investigation_phases, [:status])
    create index(:investigation_phases, [:started_at])
    create unique_index(:investigation_phases, [:case_id, :phase_name])

    # Create graph data storage for network analysis
    create table(:investigation_graph_nodes, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :node_id, :string, null: false
      add :node_type, :string, null: false  # person, company, property, contract, etc.
      add :entity_id, :string  # External ID (ICO, ID number, etc.)
      add :name, :string
      add :attributes, :map, default: %{}
      add :confidence_score, :float, default: 1.0
      add :source_templates, {:array, :string}, default: []
      add :first_discovered, :utc_datetime, null: false
      add :last_updated, :utc_datetime, null: false
      add :verification_status, :string, default: "unverified"

      timestamps()
    end

    create index(:investigation_graph_nodes, [:case_id])
    create index(:investigation_graph_nodes, [:node_type])
    create index(:investigation_graph_nodes, [:entity_id])
    create index(:investigation_graph_nodes, [:verification_status])
    create unique_index(:investigation_graph_nodes, [:case_id, :node_id])

    create table(:investigation_graph_edges, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :case_id, references(:investigation_cases, column: :case_id, type: :string, on_delete: :delete_all), null: false
      add :source_node_id, references(:investigation_graph_nodes, type: :binary_id, on_delete: :delete_all), null: false
      add :target_node_id, references(:investigation_graph_nodes, type: :binary_id, on_delete: :delete_all), null: false
      add :relationship_type, :string, null: false  # ownership, management, control, contract, etc.
      add :relationship_strength, :float, default: 1.0
      add :attributes, :map, default: %{}
      add :temporal_start, :utc_datetime
      add :temporal_end, :utc_datetime
      add :confidence_score, :float, default: 1.0
      add :source_templates, {:array, :string}, default: []
      add :evidence_references, {:array, :string}, default: []

      timestamps()
    end

    create index(:investigation_graph_edges, [:case_id])
    create index(:investigation_graph_edges, [:source_node_id])
    create index(:investigation_graph_edges, [:target_node_id])
    create index(:investigation_graph_edges, [:relationship_type])
    create unique_index(:investigation_graph_edges, [:case_id, :source_node_id, :target_node_id, :relationship_type])

    # Add constraints for data integrity
    create constraint(:investigation_cases, :valid_ethics_mode,
      check: "ethics_mode IN ('strict', 'balanced', 'experimental')")

    create constraint(:investigation_cases, :valid_disclosure_strategy,
      check: "disclosure_strategy IN ('tiered', 'manual', 'none', 'embargoed')")

    create constraint(:investigation_cases, :valid_status,
      check: "status IN ('initialized', 'ingesting', 'linking', 'analysis', 'review', 'staged', 'disclosed', 'archived')")

    create constraint(:investigation_cases, :valid_priority,
      check: "priority IN ('low', 'normal', 'high', 'critical')")

    create constraint(:investigation_cases, :positive_quotas,
      check: "quota_ingest_rate_per_min > 0 AND quota_storage_mb > 0 AND quota_cpu_minutes > 0")

    create constraint(:investigation_cases, :valid_scores,
      check: "risk_score >= 0.0 AND risk_score <= 1.0 AND bias_score >= -1.0 AND bias_score <= 1.0")

    create constraint(:investigation_evidence_files, :positive_size,
      check: "size_bytes > 0")

    create constraint(:investigation_namespace_metrics, :valid_utilization,
      check: "utilization_percentage >= 0.0 AND utilization_percentage <= 200.0")

    create constraint(:investigation_phases, :valid_progress,
      check: "progress_percentage >= 0.0 AND progress_percentage <= 100.0")

    create constraint(:investigation_graph_nodes, :valid_confidence,
      check: "confidence_score >= 0.0 AND confidence_score <= 1.0")

    create constraint(:investigation_graph_edges, :valid_relationship_strength,
      check: "relationship_strength >= 0.0 AND relationship_strength <= 1.0")
  end
end