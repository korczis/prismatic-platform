defmodule Prismatic.Repo.Migrations.CreateAiDriftSchema do
  @moduledoc """
  Comprehensive AI Drift Database Schema Migration.
  """

  use Ecto.Migration

  def up do
    execute("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"")
    execute("CREATE EXTENSION IF NOT EXISTS \"btree_gin\"")

    create_if_not_exists table(:ai_drift_policies, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:name, :string, null: false)
      add(:description, :text)
      add(:version, :string, null: false)
      add(:cost_fp, :float, null: false)
      add(:cost_fn, :float, null: false)
      add(:profile, :string, null: false)
      add(:tests, {:array, :string}, null: false, default: [])
      add(:calibration_method, :string, null: false)
      add(:derived_threshold, :float, null: false)
      add(:is_active, :boolean, default: false, null: false)
      add(:environment, :string, null: false, default: "development")
      add(:metadata, :map, default: %{}, null: false)
      add(:created_by, :string)
      add(:activated_at, :utc_datetime)
      add(:deactivated_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:ai_drift_policies, [:is_active]))
    create_if_not_exists(index(:ai_drift_policies, [:environment]))
    create_if_not_exists(index(:ai_drift_policies, [:environment, :is_active]))
    create_if_not_exists(index(:ai_drift_policies, [:version]))
    create_if_not_exists(index(:ai_drift_policies, [:created_by]))

    create_if_not_exists(
      unique_index(:ai_drift_policies, [:name, :version],
        name: :ai_drift_policies_name_version_idx
      )
    )

    create_if_not_exists(
      unique_index(:ai_drift_policies, [:environment, :is_active],
        where: "is_active = true",
        name: :ai_drift_policies_single_active_idx
      )
    )

    create_if_not_exists table(:ai_drift_policy_versions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:version, :string, null: false)
      add(:changes, :map, default: %{}, null: false)
      add(:changelog, :text)
      add(:created_by, :string, null: false)
      add(:activation_status, :string, default: "draft", null: false)

      add(
        :parent_version_id,
        references(:ai_drift_policy_versions, on_delete: :nilify_all, type: :binary_id)
      )

      add(:metadata, :map, default: %{}, null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:ai_drift_policy_versions, [:policy_id]))
    create_if_not_exists(index(:ai_drift_policy_versions, [:version]))
    create_if_not_exists(index(:ai_drift_policy_versions, [:activation_status]))
    create_if_not_exists(index(:ai_drift_policy_versions, [:parent_version_id]))

    create_if_not_exists(
      unique_index(:ai_drift_policy_versions, [:policy_id, :version],
        name: :ai_drift_policy_versions_policy_version_idx
      )
    )

    create_if_not_exists table(:ai_drift_deployments, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :restrict, type: :binary_id),
        null: false
      )

      add(:environment, :string, null: false)
      add(:rollout_strategy, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:progress, :integer, default: 0, null: false)
      add(:canary_percentage, :integer)
      add(:health_metrics, :map, default: %{}, null: false)
      add(:error_message, :text)
      add(:is_rollback, :boolean, default: false, null: false)
      add(:rollback_target_version, :string)
      add(:rollback_reason, :text)
      add(:started_at, :utc_datetime, null: false)
      add(:completed_at, :utc_datetime)
      add(:deployment_duration_ms, :bigint)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:ai_drift_deployments, [:policy_id]))
    create_if_not_exists(index(:ai_drift_deployments, [:environment]))
    create_if_not_exists(index(:ai_drift_deployments, [:status]))
    create_if_not_exists(index(:ai_drift_deployments, [:is_rollback]))
    create_if_not_exists(index(:ai_drift_deployments, [:started_at]))
    create_if_not_exists(index(:ai_drift_deployments, [:environment, :status]))
    create_if_not_exists(index(:ai_drift_deployments, [:policy_id, :status]))

    create_if_not_exists table(:ai_drift_audit_logs, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :nilify_all, type: :binary_id)
      )

      add(
        :policy_version_id,
        references(:ai_drift_policy_versions, on_delete: :nilify_all, type: :binary_id)
      )

      add(:action, :string, null: false)
      add(:actor, :string, null: false)
      add(:metadata, :map, default: %{}, null: false)
      add(:changes, :map, default: %{}, null: false)
      add(:ip_address, :string)
      add(:user_agent, :text)
      add(:session_id, :string)
      add(:request_id, :string)
      add(:environment, :string)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create_if_not_exists(index(:ai_drift_audit_logs, [:policy_id]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:policy_version_id]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:action]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:actor]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:inserted_at]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:session_id]))
    create_if_not_exists(index(:ai_drift_audit_logs, [:request_id]))

    create_if_not_exists table(:ai_drift_decisions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :restrict, type: :binary_id),
        null: false
      )

      add(:request_id, :string, null: false)
      add(:detected, :boolean, null: false)
      add(:probability, :float, null: false)
      add(:threshold, :float, null: false)
      add(:policy_version, :string, null: false)
      add(:ensemble_scores, :map, default: %{}, null: false)
      add(:calibration_data, :map, default: %{}, null: false)
      add(:uncertainty_data, :map, default: %{}, null: false)
      add(:monitoring_data, :map, default: %{}, null: false)
      add(:artifact_data, :map, default: %{}, null: false)
      add(:gates_passed, :boolean)
      add(:reference_sample_size, :integer)
      add(:observed_sample_size, :integer)
      add(:execution_time_ms, :integer)
      add(:environment, :string, null: false)
      add(:model_name, :string)
      add(:model_version, :string)
      add(:drift_type, :string)
      add(:confidence_score, :float)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create_if_not_exists(index(:ai_drift_decisions, [:policy_id]))
    create_if_not_exists(index(:ai_drift_decisions, [:request_id]))
    create_if_not_exists(index(:ai_drift_decisions, [:detected]))
    create_if_not_exists(index(:ai_drift_decisions, [:probability]))
    create_if_not_exists(index(:ai_drift_decisions, [:environment]))
    create_if_not_exists(index(:ai_drift_decisions, [:model_name]))
    create_if_not_exists(index(:ai_drift_decisions, [:inserted_at]))
    create_if_not_exists(index(:ai_drift_decisions, [:policy_id, :detected]))
    create_if_not_exists(index(:ai_drift_decisions, [:policy_id, :inserted_at]))

    create_if_not_exists table(:ai_drift_calibrations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:method, :string, null: false)
      add(:parameters, :map, default: %{}, null: false)
      add(:training_data_size, :integer, null: false)
      add(:validation_metrics, :map, default: %{}, null: false)
      add(:is_active, :boolean, default: false, null: false)
      add(:trained_at, :utc_datetime, null: false)
      add(:expires_at, :utc_datetime)
      add(:training_duration_ms, :integer)
      add(:environment, :string, null: false)
      add(:model_version, :string)
      add(:feature_importance, :map, default: %{}, null: false)
      add(:calibration_curve_data, :map, default: %{}, null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:ai_drift_calibrations, [:policy_id]))
    create_if_not_exists(index(:ai_drift_calibrations, [:method]))
    create_if_not_exists(index(:ai_drift_calibrations, [:is_active]))
    create_if_not_exists(index(:ai_drift_calibrations, [:environment]))
    create_if_not_exists(index(:ai_drift_calibrations, [:trained_at]))
    create_if_not_exists(index(:ai_drift_calibrations, [:expires_at]))

    create_if_not_exists(
      unique_index(:ai_drift_calibrations, [:policy_id, :is_active],
        where: "is_active = true",
        name: :ai_drift_calibrations_single_active_idx
      )
    )

    create_if_not_exists table(:ai_drift_golden_cases, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:case_id, :string, null: false)
      add(:description, :text, null: false)
      add(:reference_data, {:array, :float}, null: false)
      add(:observed_data, {:array, :float}, null: false)
      add(:expected_drift, :boolean, null: false)
      add(:category, :string, null: false)
      add(:difficulty_level, :string, default: "medium", null: false)
      add(:synthetic, :boolean, default: true, null: false)
      add(:source_description, :text)
      add(:tags, {:array, :string}, default: [], null: false)
      add(:validation_results, :map, default: %{}, null: false)
      add(:last_tested_at, :utc_datetime)
      add(:is_active, :boolean, default: true, null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:ai_drift_golden_cases, [:case_id]))
    create_if_not_exists(index(:ai_drift_golden_cases, [:expected_drift]))
    create_if_not_exists(index(:ai_drift_golden_cases, [:category]))
    create_if_not_exists(index(:ai_drift_golden_cases, [:difficulty_level]))
    create_if_not_exists(index(:ai_drift_golden_cases, [:is_active]))
    create_if_not_exists(index(:ai_drift_golden_cases, [:last_tested_at]))

    create_if_not_exists(
      unique_index(:ai_drift_golden_cases, [:case_id], name: :ai_drift_golden_cases_case_id_idx)
    )

    create_if_not_exists table(:ai_drift_monitoring, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(
        :policy_id,
        references(:ai_drift_policies, on_delete: :delete_all, type: :binary_id)
      )

      add(:metric_type, :string, null: false)
      add(:metric_name, :string, null: false)
      add(:metric_value, :float, null: false)
      add(:threshold, :float)
      add(:status, :string, null: false, default: "normal")
      add(:details, :map, default: %{}, null: false)
      add(:environment, :string, null: false)
      add(:component, :string)
      add(:alert_sent, :boolean, default: false, null: false)
      add(:resolution_notes, :text)
      add(:resolved_at, :utc_datetime)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create_if_not_exists(index(:ai_drift_monitoring, [:policy_id]))
    create_if_not_exists(index(:ai_drift_monitoring, [:metric_type]))
    create_if_not_exists(index(:ai_drift_monitoring, [:metric_name]))
    create_if_not_exists(index(:ai_drift_monitoring, [:status]))
    create_if_not_exists(index(:ai_drift_monitoring, [:environment]))
    create_if_not_exists(index(:ai_drift_monitoring, [:inserted_at]))
    create_if_not_exists(index(:ai_drift_monitoring, [:alert_sent]))
    create_if_not_exists(index(:ai_drift_monitoring, [:policy_id, :metric_type]))
    create_if_not_exists(index(:ai_drift_monitoring, [:environment, :status]))

    create_if_not_exists(
      index(:ai_drift_decisions, [:inserted_at],
        where: "detected = true",
        name: :ai_drift_decisions_drift_detected_time_idx
      )
    )

    create_if_not_exists(
      index(:ai_drift_monitoring, [:inserted_at],
        where: "status != 'normal'",
        name: :ai_drift_monitoring_alerts_time_idx
      )
    )

    if System.get_env("ENABLE_TIMESCALEDB") == "true" do
      execute("""
      SELECT create_hypertable(
        'ai_drift_decisions',
        'inserted_at',
        chunk_time_interval => INTERVAL '1 day',
        if_not_exists => TRUE
      )
      """)

      execute("""
      SELECT create_hypertable(
        'ai_drift_monitoring',
        'inserted_at',
        chunk_time_interval => INTERVAL '1 hour',
        if_not_exists => TRUE
      )
      """)
    end

    execute("""
    CREATE OR REPLACE FUNCTION ai_drift_policy_audit_trigger()
    RETURNS TRIGGER AS $$
    BEGIN
      IF TG_OP = 'INSERT' THEN
        INSERT INTO ai_drift_audit_logs (
          policy_id,
          action,
          actor,
          changes,
          metadata,
          environment,
          inserted_at
        )
        VALUES (
          NEW.id,
          'policy_created',
          COALESCE(NEW.created_by, 'system'),
          row_to_json(NEW),
          '{}'::jsonb,
          NEW.environment,
          NOW()
        );

        RETURN NEW;
      ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO ai_drift_audit_logs (
          policy_id,
          action,
          actor,
          changes,
          metadata,
          environment,
          inserted_at
        )
        VALUES (
          NEW.id,
          'policy_updated',
          COALESCE(NEW.created_by, 'system'),
          json_build_object('old', row_to_json(OLD), 'new', row_to_json(NEW)),
          '{}'::jsonb,
          NEW.environment,
          NOW()
        );

        RETURN NEW;
      ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO ai_drift_audit_logs (
          policy_id,
          action,
          actor,
          changes,
          metadata,
          environment,
          inserted_at
        )
        VALUES (
          OLD.id,
          'policy_deleted',
          'system',
          row_to_json(OLD),
          '{}'::jsonb,
          OLD.environment,
          NOW()
        );

        RETURN OLD;
      END IF;

      RETURN NULL;
    END;
    $$ LANGUAGE plpgsql;
    """)

    execute("""
    DROP TRIGGER IF EXISTS ai_drift_policies_audit_trigger
    ON ai_drift_policies
    """)

    execute("""
    CREATE TRIGGER ai_drift_policies_audit_trigger
      AFTER INSERT OR UPDATE OR DELETE ON ai_drift_policies
      FOR EACH ROW
      EXECUTE FUNCTION ai_drift_policy_audit_trigger()
    """)

    add_constraint_if_not_exists(
      :ai_drift_policies,
      :cost_fp_positive,
      "cost_fp > 0"
    )

    add_constraint_if_not_exists(
      :ai_drift_policies,
      :cost_fn_positive,
      "cost_fn > 0"
    )

    add_constraint_if_not_exists(
      :ai_drift_policies,
      :derived_threshold_range,
      "derived_threshold >= 0 AND derived_threshold <= 1"
    )

    add_constraint_if_not_exists(
      :ai_drift_policies,
      :valid_profile,
      "profile IN ('conservative', 'balanced', 'aggressive')"
    )

    add_constraint_if_not_exists(
      :ai_drift_policies,
      :valid_calibration_method,
      "calibration_method IN ('platt', 'isotonic')"
    )

    add_constraint_if_not_exists(
      :ai_drift_deployments,
      :progress_range,
      "progress >= 0 AND progress <= 100"
    )

    add_constraint_if_not_exists(
      :ai_drift_deployments,
      :canary_percentage_range,
      "canary_percentage IS NULL OR (canary_percentage > 0 AND canary_percentage <= 50)"
    )

    add_constraint_if_not_exists(
      :ai_drift_deployments,
      :valid_environment,
      "environment IN ('development', 'staging', 'production')"
    )

    add_constraint_if_not_exists(
      :ai_drift_deployments,
      :valid_rollout_strategy,
      "rollout_strategy IN ('immediate', 'canary', 'blue_green')"
    )

    add_constraint_if_not_exists(
      :ai_drift_deployments,
      :valid_status,
      "status IN ('pending', 'in_progress', 'completed', 'failed', 'rolled_back')"
    )

    add_constraint_if_not_exists(
      :ai_drift_decisions,
      :probability_range,
      "probability >= 0 AND probability <= 1"
    )

    add_constraint_if_not_exists(
      :ai_drift_decisions,
      :threshold_range,
      "threshold >= 0 AND threshold <= 1"
    )

    add_constraint_if_not_exists(
      :ai_drift_decisions,
      :sample_sizes_positive,
      "reference_sample_size IS NULL OR observed_sample_size IS NULL OR (reference_sample_size > 0 AND observed_sample_size > 0)"
    )

    add_constraint_if_not_exists(
      :ai_drift_decisions,
      :confidence_score_range,
      "confidence_score IS NULL OR (confidence_score >= 0 AND confidence_score <= 1)"
    )

    add_constraint_if_not_exists(
      :ai_drift_calibrations,
      :training_data_size_positive,
      "training_data_size > 0"
    )

    add_constraint_if_not_exists(
      :ai_drift_calibrations,
      :training_duration_non_negative,
      "training_duration_ms IS NULL OR training_duration_ms >= 0"
    )

    add_constraint_if_not_exists(
      :ai_drift_golden_cases,
      :valid_category,
      "category IN ('no_drift', 'shift_drift', 'scale_drift', 'complex_drift')"
    )

    add_constraint_if_not_exists(
      :ai_drift_golden_cases,
      :valid_difficulty,
      "difficulty_level IN ('easy', 'medium', 'hard', 'expert')"
    )

    add_constraint_if_not_exists(
      :ai_drift_monitoring,
      :valid_monitoring_status,
      "status IN ('normal', 'warning', 'critical')"
    )

    execute("""
    COMMENT ON TABLE ai_drift_policies IS
    'Core AI drift detection policies with cost models and risk profiles'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_policy_versions IS
    'Version history tracking for policy changes and activations'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_deployments IS
    'Deployment tracking with rollout strategies and health monitoring'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_audit_logs IS
    'Complete forensic audit trail for all policy and deployment changes'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_decisions IS
    'Drift detection decisions with full pipeline context'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_calibrations IS
    'Calibration parameters and validation metrics for drift models'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_golden_cases IS
    'Golden dataset for regression testing and pipeline validation'
    """)

    execute("""
    COMMENT ON TABLE ai_drift_monitoring IS
    'System monitoring metrics and health status tracking'
    """)
  end

  def down do
    execute("""
    DROP TRIGGER IF EXISTS ai_drift_policies_audit_trigger
    ON ai_drift_policies
    """)

    execute("""
    DROP FUNCTION IF EXISTS ai_drift_policy_audit_trigger()
    """)

    if System.get_env("ENABLE_TIMESCALEDB") == "true" do
      execute("DROP TABLE IF EXISTS ai_drift_decisions CASCADE")
      execute("DROP TABLE IF EXISTS ai_drift_monitoring CASCADE")
    end

    drop_if_exists(table(:ai_drift_monitoring))
    drop_if_exists(table(:ai_drift_golden_cases))
    drop_if_exists(table(:ai_drift_calibrations))
    drop_if_exists(table(:ai_drift_decisions))
    drop_if_exists(table(:ai_drift_audit_logs))
    drop_if_exists(table(:ai_drift_deployments))
    drop_if_exists(table(:ai_drift_policy_versions))
    drop_if_exists(table(:ai_drift_policies))
  end

  defp add_constraint_if_not_exists(table, constraint_name, check_sql) do
    execute("""
    DO $$
    BEGIN
      ALTER TABLE #{table}
      ADD CONSTRAINT #{constraint_name}
      CHECK (#{check_sql});
    EXCEPTION
      WHEN duplicate_object THEN NULL;
    END $$;
    """)
  end
end
