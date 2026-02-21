defmodule AppAiDrift.Repo.Migrations.CreateGovernanceTables do
  use Ecto.Migration

  def change do
    # Decision Registry table
    create table(:ai_drift_decisions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :model_id, :string, null: false
      add :request_id, :binary_id, null: false
      add :decision_type, :string, null: false
      add :confidence_score, :float, null: false
      add :risk_level, :string, null: false
      add :intent_classification, :map
      add :timing_context, :map
      add :narrative, :text
      add :metadata, :map
      add :compliance_status, :string
      add :audit_trail, {:array, :map}, default: []

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_decisions, [:model_id])
    create index(:ai_drift_decisions, [:request_id])
    create index(:ai_drift_decisions, [:decision_type])
    create index(:ai_drift_decisions, [:risk_level])
    create index(:ai_drift_decisions, [:inserted_at])

    # Non-Conclusion Registry table
    create table(:ai_drift_non_conclusions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, references(:ai_drift_decisions, type: :binary_id, on_delete: :delete_all)
      add :model_id, :string, null: false
      add :uncertainty_type, :string, null: false
      add :uncertainty_score, :float, null: false
      add :missing_context, {:array, :string}, default: []
      add :recommended_actions, {:array, :map}, default: []
      add :human_review_required, :boolean, default: false
      add :escalation_level, :integer, default: 0
      add :resolution_status, :string, default: "pending"
      add :resolved_at, :utc_datetime_usec
      add :resolved_by, :string
      add :resolution_notes, :text

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_non_conclusions, [:decision_id])
    create index(:ai_drift_non_conclusions, [:model_id])
    create index(:ai_drift_non_conclusions, [:uncertainty_type])
    create index(:ai_drift_non_conclusions, [:resolution_status])

    # Risk Accumulation table
    create table(:ai_drift_risk_accumulations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :model_id, :string, null: false
      add :time_window, :string, null: false
      add :total_decisions, :integer, default: 0
      add :high_risk_count, :integer, default: 0
      add :medium_risk_count, :integer, default: 0
      add :low_risk_count, :integer, default: 0
      add :accumulated_risk_score, :float, default: 0.0
      add :average_confidence, :float, default: 0.0
      add :non_conclusion_rate, :float, default: 0.0
      add :alert_triggered, :boolean, default: false
      add :alert_triggered_at, :utc_datetime_usec
      add :risk_trends, :map
      add :statistical_summary, :map

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ai_drift_risk_accumulations, [:model_id, :time_window])
    create index(:ai_drift_risk_accumulations, [:accumulated_risk_score])
    create index(:ai_drift_risk_accumulations, [:alert_triggered])

    # Intent Classifications table
    create table(:ai_drift_intent_classifications, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, references(:ai_drift_decisions, type: :binary_id, on_delete: :delete_all)
      add :intent_type, :string, null: false
      add :confidence_score, :float, null: false
      add :sub_intents, {:array, :string}, default: []
      add :context_factors, :map
      add :compliance_implications, {:array, :string}, default: []
      add :recommended_guardrails, {:array, :map}, default: []

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_intent_classifications, [:decision_id])
    create index(:ai_drift_intent_classifications, [:intent_type])
    create index(:ai_drift_intent_classifications, [:confidence_score])

    # Timing Context table
    create table(:ai_drift_timing_contexts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, references(:ai_drift_decisions, type: :binary_id, on_delete: :delete_all)
      add :request_time, :utc_datetime_usec, null: false
      add :response_time, :utc_datetime_usec, null: false
      add :processing_duration_ms, :integer, null: false
      add :business_context, :string
      add :peak_hours, :boolean, default: false
      add :holiday_period, :boolean, default: false
      add :maintenance_window, :boolean, default: false
      add :temporal_patterns, :map

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_timing_contexts, [:decision_id])
    create index(:ai_drift_timing_contexts, [:request_time])
    create index(:ai_drift_timing_contexts, [:business_context])

    # Alert Routing table
    create table(:ai_drift_alert_routes, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :alert_id, references(:ai_drift_alerts, type: :binary_id)
      add :route_type, :string, null: false
      add :severity_level, :string, null: false
      add :recipients, {:array, :string}, default: []
      add :channels, {:array, :string}, default: []
      add :delivery_status, :string, default: "pending"
      add :delivered_at, :utc_datetime_usec
      add :delivery_attempts, :integer, default: 0
      add :last_attempt_at, :utc_datetime_usec
      add :error_message, :text
      add :acknowledgement_required, :boolean, default: false
      add :acknowledged_at, :utc_datetime_usec
      add :acknowledged_by, :string

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_alert_routes, [:alert_id])
    create index(:ai_drift_alert_routes, [:severity_level])
    create index(:ai_drift_alert_routes, [:delivery_status])

    # Narrative Generation table
    create table(:ai_drift_narratives, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, references(:ai_drift_decisions, type: :binary_id, on_delete: :delete_all)
      add :narrative_type, :string, null: false
      add :audience, :string, null: false
      add :language, :string, default: "en"
      add :content, :text, null: false
      add :key_points, {:array, :string}, default: []
      add :evidence_references, {:array, :map}, default: []
      add :compliance_statements, {:array, :string}, default: []
      add :generated_at, :utc_datetime_usec, null: false
      add :approved, :boolean, default: false
      add :approved_by, :string
      add :approved_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_narratives, [:decision_id])
    create index(:ai_drift_narratives, [:narrative_type])
    create index(:ai_drift_narratives, [:audience])
    create index(:ai_drift_narratives, [:approved])
  end
end
