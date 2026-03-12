defmodule Prismatic.Repo.Migrations.CreateAiDriftSchema do
  use Ecto.Migration

  @moduledoc """
  Comprehensive AI Drift Database Schema Migration

  Creates tables for AI drift monitoring, calibration, and enterprise management:
  - ai_drift_policies: Versioned drift detection policies with cost models
  - ai_drift_policy_versions: Version history and activation tracking
  - ai_drift_deployments: Deployment tracking with rollout strategies
  - ai_drift_audit_logs: Full forensic audit trail
  - ai_drift_decisions: Detection decisions with full context
  - ai_drift_calibrations: Calibration parameters and validation
  - ai_drift_golden_cases: Golden dataset for regression testing
  - ai_drift_monitoring: System monitoring and health metrics
  """

  def up do
    # Enable PostgreSQL extensions
    execute "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"", ""
    execute "CREATE EXTENSION IF NOT EXISTS \"btree_gin\"", ""

    # ai_drift_policies - Core policy definitions
    create_if_not_exists table(:ai_drift_policies, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")
      add :name, :string, null: false
      add :description, :text
      add :version, :string, null: false
      add :cost_fp, :float, null: false
      add :cost_fn, :float, null: false
      # conservative, balanced, aggressive
      add :profile, :string, null: false
      add :tests, {:array, :string}, null: false, default: []
      # platt, isotonic
      add :calibration_method, :string, null: false
      add :derived_threshold, :float, null: false
      add :is_active, :boolean, default: false
      add :environment, :string, null: false, default: "development"
      add :metadata, :map, default: %{}
      add :created_by, :string
      add :activated_at, :utc_datetime
      add :deactivated_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    # Indexes for policies
    create_if_not_exists index(:ai_drift_policies, [:is_active])
    create_if_not_exists index(:ai_drift_policies, [:environment])
    create_if_not_exists index(:ai_drift_policies, [:environment, :is_active])
    create_if_not_exists index(:ai_drift_policies, [:version])
    create_if_not_exists index(:ai_drift_policies, [:created_by])

    create_if_not_exists unique_index(:ai_drift_policies, [:name, :version],
                           name: :ai_drift_policies_name_version_idx
                         )

    create_if_not_exists unique_index(:ai_drift_policies, [:environment, :is_active],
                           where: "is_active = true",
                           name: :ai_drift_policies_single_active_idx
                         )

    # ai_drift_policy_versions - Version history tracking
    create_if_not_exists table(:ai_drift_policy_versions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")

      add :policy_id, references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id),
        null: false

      add :version, :string, null: false
      add :changes, :map, default: %{}
      add :changelog, :text
      add :created_by, :string, null: false
      # draft, active, deprecated, archived
      add :activation_status, :string, default: "draft"

      add :parent_version_id,
          references(:ai_drift_policy_versions, on_delete: :nilify_all, type: :binary_id)

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    # Indexes for policy versions
    create_if_not_exists index(:ai_drift_policy_versions, [:policy_id])
    create_if_not_exists index(:ai_drift_policy_versions, [:version])
    create_if_not_exists index(:ai_drift_policy_versions, [:activation_status])
    create_if_not_exists index(:ai_drift_policy_versions, [:parent_version_id])

    create_if_not_exists unique_index(:ai_drift_policy_versions, [:policy_id, :version],
                           name: :ai_drift_policy_versions_policy_version_idx
                         )

    # ai_drift_deployments - Deployment tracking with rollout strategies
    create_if_not_exists table(:ai_drift_deployments, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")

      add :policy_id, references(:ai_drift_policies, on_delete: :restrict, type: :binary_id),
        null: false

      # development, staging, production
      add :environment, :string, null: false
      # immediate, canary, blue_green
      add :rollout_strategy, :string, null: false
      # pending, in_progress, completed, failed, rolled_back
      add :status, :string, null: false, default: "pending"
      add :progress, :integer, default: 0
      add :canary_percentage, :integer
      add :health_metrics, :map, default: %{}
      add :error_message, :text
      add :is_rollback, :boolean, default: false
      add :rollback_target_version, :string
      add :rollback_reason, :text
      add :started_at, :utc_datetime, null: false
      add :completed_at, :utc_datetime
      add :deployment_duration_ms, :bigint

      timestamps(type: :utc_datetime)
    end

    # Indexes for deployments
    create_if_not_exists index(:ai_drift_deployments, [:policy_id])
    create_if_not_exists index(:ai_drift_deployments, [:environment])
    create_if_not_exists index(:ai_drift_deployments, [:status])
    create_if_not_exists index(:ai_drift_deployments, [:is_rollback])
    create_if_not_exists index(:ai_drift_deployments, [:started_at])
    create_if_not_exists index(:ai_drift_deployments, [:environment, :status])
    create_if_not_exists index(:ai_drift_deployments, [:policy_id, :status])

    # ai_drift_audit_logs - Full forensic audit trail
    create_if_not_exists table(:ai_drift_audit_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")

      add :policy_id, references(:ai_drift_policies, on_delete: :restrict, type: :binary_id),
        null: false

      add :policy_version_id,
          references(:ai_drift_policy_versions, on_delete: :restrict, type: :binary_id)

      # policy_created, policy_updated, version_created, deployment_started, etc
      add :action, :string, null: false
      add :actor, :string, null: false
      add :metadata, :map, default: %{}
      add :changes, :map, default: %{}
      add :ip_address, :string
      add :user_agent, :text
      add :session_id, :string
      add :request_id, :string
      add :environment, :string

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # Indexes for audit logs
    create_if_not_exists index(:ai_drift_audit_logs, [:policy_id])
    create_if_not_exists index(:ai_drift_audit_logs, [:policy_version_id])
    create_if_not_exists index(:ai_drift_audit_logs, [:action])
    create_if_not_exists index(:ai_drift_audit_logs, [:actor])
    create_if_not_exists index(:ai_drift_audit_logs, [:inserted_at])
    create_if_not_exists index(:ai_drift_audit_logs, [:session_id])
    create_if_not_exists index(:ai_drift_audit_logs, [:request_id])

    # ai_drift_decisions - Detection decisions with full forensic context
    create_if_not_exists table(:ai_drift_decisions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")

      add :policy_id, references(:ai_drift_policies, on_delete: :restrict, type: :binary_id),
        null: false

      add :request_id, :string, null: false
      add :detected, :boolean, null: false
      add :probability, :float, null: false
      add :threshold, :float, null: false
      add :policy_version, :string, null: false
      # Raw ensemble test outputs
      add :ensemble_scores, :map, default: %{}
      # Calibration layer outputs
      add :calibration_data, :map, default: %{}
      # Uncertainty quantification
      add :uncertainty_data, :map, default: %{}
      # Layer 5 monitoring results
      add :monitoring_data, :map, default: %{}
      # Forensic stamps
      add :artifact_data, :map, default: %{}
      add :gates_passed, :boolean
      add :reference_sample_size, :integer
      add :observed_sample_size, :integer
      add :execution_time_ms, :integer
      add :environment, :string, null: false
      add :model_name, :string
      add :model_version, :string
      # distribution_shift, concept_drift, data_quality
      add :drift_type, :string
      add :confidence_score, :float

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # Indexes for decisions
    create_if_not_exists index(:ai_drift_decisions, [:policy_id])
    create_if_not_exists index(:ai_drift_decisions, [:request_id])
    create_if_not_exists index(:ai_drift_decisions, [:detected])
    create_if_not_exists index(:ai_drift_decisions, [:probability])
    create_if_not_exists index(:ai_drift_decisions, [:environment])
    create_if_not_exists index(:ai_drift_decisions, [:model_name])
    create_if_not_exists index(:ai_drift_decisions, [:inserted_at])
    create_if_not_exists index(:ai_drift_decisions, [:policy_id, :detected])
    create_if_not_exists index(:ai_drift_decisions, [:policy_id, :inserted_at])

    # ai_drift_calibrations - Calibration parameters and validation
    create_if_not_exists table(:ai_drift_calibrations, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")

      add :policy_id, references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id),
        null: false

      # platt, isotonic
      add :method, :string, null: false
      # Serialized calibration parameters
      add :parameters, :map, default: %{}
      add :training_data_size, :integer, null: false
      # ECE, Brier score, etc
      add :validation_metrics, :map, default: %{}
      add :is_active, :boolean, default: false
      add :trained_at, :utc_datetime, null: false
      add :expires_at, :utc_datetime
      add :training_duration_ms, :integer
      add :environment, :string, null: false
      add :model_version, :string
      add :feature_importance, :map, default: %{}
      add :calibration_curve_data, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    # Indexes for calibrations
    create_if_not_exists index(:ai_drift_calibrations, [:policy_id])
    create_if_not_exists index(:ai_drift_calibrations, [:method])
    create_if_not_exists index(:ai_drift_calibrations, [:is_active])
    create_if_not_exists index(:ai_drift_calibrations, [:environment])
    create_if_not_exists index(:ai_drift_calibrations, [:trained_at])
    create_if_not_exists index(:ai_drift_calibrations, [:expires_at])

    create_if_not_exists unique_index(:ai_drift_calibrations, [:policy_id, :is_active],
                           where: "is_active = true",
                           name: :ai_drift_calibrations_single_active_idx
                         )

    # ai_drift_golden_cases - Golden dataset for regression testing
    create_if_not_exists table(:ai_drift_golden_cases, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")
      add :case_id, :string, null: false
      add :description, :text, null: false
      add :reference_data, {:array, :float}, null: false
      add :observed_data, {:array, :float}, null: false
      add :expected_drift, :boolean, null: false
      # no_drift, shift_drift, scale_drift, complex_drift
      add :category, :string, null: false
      # easy, medium, hard, expert
      add :difficulty_level, :string, default: "medium"
      add :synthetic, :boolean, default: true
      add :source_description, :text
      add :tags, {:array, :string}, default: []
      add :validation_results, :map, default: %{}
      add :last_tested_at, :utc_datetime
      add :is_active, :boolean, default: true

      timestamps(type: :utc_datetime)
    end

    # Indexes for golden cases
    create_if_not_exists index(:ai_drift_golden_cases, [:case_id])
    create_if_not_exists index(:ai_drift_golden_cases, [:expected_drift])
    create_if_not_exists index(:ai_drift_golden_cases, [:category])
    create_if_not_exists index(:ai_drift_golden_cases, [:difficulty_level])
    create_if_not_exists index(:ai_drift_golden_cases, [:is_active])
    create_if_not_exists index(:ai_drift_golden_cases, [:last_tested_at])

    create_if_not_exists unique_index(:ai_drift_golden_cases, [:case_id],
                           name: :ai_drift_golden_cases_case_id_idx
                         )

    # ai_drift_monitoring - System monitoring and health metrics
    create_if_not_exists table(:ai_drift_monitoring, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()")
      add :policy_id, references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id)
      # calibration_drift, system_health, performance, error_rate
      add :metric_type, :string, null: false
      add :metric_name, :string, null: false
      add :metric_value, :float, null: false
      add :threshold, :float
      # normal, warning, critical
      add :status, :string, null: false, default: "normal"
      add :details, :map, default: %{}
      add :environment, :string, null: false
      # ensemble, calibration, uncertainty, monitoring
      add :component, :string
      add :alert_sent, :boolean, default: false
      add :resolution_notes, :text
      add :resolved_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # Indexes for monitoring
    create_if_not_exists index(:ai_drift_monitoring, [:policy_id])
    create_if_not_exists index(:ai_drift_monitoring, [:metric_type])
    create_if_not_exists index(:ai_drift_monitoring, [:metric_name])
    create_if_not_exists index(:ai_drift_monitoring, [:status])
    create_if_not_exists index(:ai_drift_monitoring, [:environment])
    create_if_not_exists index(:ai_drift_monitoring, [:inserted_at])
    create_if_not_exists index(:ai_drift_monitoring, [:alert_sent])
    create_if_not_exists index(:ai_drift_monitoring, [:policy_id, :metric_type])
    create_if_not_exists index(:ai_drift_monitoring, [:environment, :status])

    # TimescaleDB hypertable for time-series data (decisions and monitoring)
    if System.get_env("ENABLE_TIMESCALEDB") == "true" do
      execute """
              SELECT create_hypertable('ai_drift_decisions', 'inserted_at',
                chunk_time_interval => INTERVAL '1 day',
                if_not_exists => TRUE
              )
              """,
              ""

      execute """
              SELECT create_hypertable('ai_drift_monitoring', 'inserted_at',
                chunk_time_interval => INTERVAL '1 hour',
                if_not_exists => TRUE
              )
              """,
              ""
    end

    # Performance optimizations with partial indexes
    create_if_not_exists index(:ai_drift_decisions, [:inserted_at],
                           where: "detected = true",
                           name: :ai_drift_decisions_drift_detected_time_idx
                         )

    create_if_not_exists index(:ai_drift_monitoring, [:inserted_at],
                           where: "status != 'normal'",
                           name: :ai_drift_monitoring_alerts_time_idx
                         )

    # Trigger for automatic audit logging
    execute """
            CREATE OR REPLACE FUNCTION ai_drift_policy_audit_trigger()
            RETURNS TRIGGER AS $$
            BEGIN
              IF TG_OP = 'INSERT' THEN
                INSERT INTO ai_drift_audit_logs (policy_id, action, actor, changes, metadata)
                VALUES (NEW.id, 'policy_created', COALESCE(NEW.created_by, 'system'), row_to_json(NEW), '{}');
                RETURN NEW;
              ELSIF TG_OP = 'UPDATE' THEN
                INSERT INTO ai_drift_audit_logs (policy_id, action, actor, changes, metadata)
                VALUES (NEW.id, 'policy_updated', COALESCE(NEW.created_by, 'system'),
                        json_build_object('old', row_to_json(OLD), 'new', row_to_json(NEW)), '{}');
                RETURN NEW;
              ELSIF TG_OP = 'DELETE' THEN
                INSERT INTO ai_drift_audit_logs (policy_id, action, actor, changes, metadata)
                VALUES (OLD.id, 'policy_deleted', 'system', row_to_json(OLD), '{}');
                RETURN OLD;
              END IF;
              RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;
            """,
            ""

    execute """
            DROP TRIGGER IF EXISTS ai_drift_policies_audit_trigger ON ai_drift_policies;
            CREATE TRIGGER ai_drift_policies_audit_trigger
              AFTER INSERT OR UPDATE OR DELETE ON ai_drift_policies
              FOR EACH ROW EXECUTE FUNCTION ai_drift_policy_audit_trigger();
            """,
            ""

    # Add constraints for data integrity (idempotent via DO $$ blocks)
    execute """
            DO $$
            BEGIN
              -- ai_drift_policies constraints
              ALTER TABLE ai_drift_policies ADD CONSTRAINT cost_fp_positive CHECK (cost_fp > 0);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_policies ADD CONSTRAINT cost_fn_positive CHECK (cost_fn > 0);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_policies ADD CONSTRAINT derived_threshold_range CHECK (derived_threshold >= 0 AND derived_threshold <= 1);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_policies ADD CONSTRAINT valid_profile CHECK (profile IN ('conservative', 'balanced', 'aggressive'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_policies ADD CONSTRAINT valid_calibration_method CHECK (calibration_method IN ('platt', 'isotonic'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_deployments ADD CONSTRAINT progress_range CHECK (progress >= 0 AND progress <= 100);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_deployments ADD CONSTRAINT canary_percentage_range CHECK (canary_percentage IS NULL OR (canary_percentage > 0 AND canary_percentage <= 50));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_deployments ADD CONSTRAINT valid_environment CHECK (environment IN ('development', 'staging', 'production'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_deployments ADD CONSTRAINT valid_rollout_strategy CHECK (rollout_strategy IN ('immediate', 'canary', 'blue_green'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_deployments ADD CONSTRAINT valid_status CHECK (status IN ('pending', 'in_progress', 'completed', 'failed', 'rolled_back'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_decisions ADD CONSTRAINT probability_range CHECK (probability >= 0 AND probability <= 1);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_decisions ADD CONSTRAINT threshold_range CHECK (threshold >= 0 AND threshold <= 1);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_decisions ADD CONSTRAINT sample_sizes_positive CHECK (reference_sample_size > 0 AND observed_sample_size > 0);
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_golden_cases ADD CONSTRAINT valid_category CHECK (category IN ('no_drift', 'shift_drift', 'scale_drift', 'complex_drift'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    execute """
            DO $$
            BEGIN
              ALTER TABLE ai_drift_golden_cases ADD CONSTRAINT valid_difficulty CHECK (difficulty_level IN ('easy', 'medium', 'hard', 'expert'));
            EXCEPTION WHEN duplicate_object THEN NULL;
            END $$;
            """,
            ""

    # Comments for documentation
    execute "COMMENT ON TABLE ai_drift_policies IS 'Core AI drift detection policies with cost models and risk profiles'",
            ""

    execute "COMMENT ON TABLE ai_drift_policy_versions IS 'Version history tracking for policy changes and activations'",
            ""

    execute "COMMENT ON TABLE ai_drift_deployments IS 'Deployment tracking with rollout strategies and health monitoring'",
            ""

    execute "COMMENT ON TABLE ai_drift_audit_logs IS 'Complete forensic audit trail for all policy and deployment changes'",
            ""

    execute "COMMENT ON TABLE ai_drift_decisions IS 'Drift detection decisions with full 5-layer pipeline context'",
            ""

    execute "COMMENT ON TABLE ai_drift_calibrations IS 'Calibration parameters and validation metrics for drift models'",
            ""

    execute "COMMENT ON TABLE ai_drift_golden_cases IS 'Golden dataset for regression testing and pipeline validation'",
            ""

    execute "COMMENT ON TABLE ai_drift_monitoring IS 'System monitoring metrics and health status tracking'",
            ""
  end

  def down do
    # Drop triggers first
    execute "DROP TRIGGER IF EXISTS ai_drift_policies_audit_trigger ON ai_drift_policies", ""
    execute "DROP FUNCTION IF EXISTS ai_drift_policy_audit_trigger()", ""

    # Drop hypertables if they exist
    if System.get_env("ENABLE_TIMESCALEDB") == "true" do
      execute "DROP TABLE IF EXISTS ai_drift_decisions CASCADE", ""
      execute "DROP TABLE IF EXISTS ai_drift_monitoring CASCADE", ""
    end

    # Drop tables in reverse dependency order
    drop_if_exists table(:ai_drift_monitoring)
    drop_if_exists table(:ai_drift_golden_cases)
    drop_if_exists table(:ai_drift_calibrations)
    drop_if_exists table(:ai_drift_decisions)
    drop_if_exists table(:ai_drift_audit_logs)
    drop_if_exists table(:ai_drift_deployments)
    drop_if_exists table(:ai_drift_policy_versions)
    drop_if_exists table(:ai_drift_policies)
  end
end
