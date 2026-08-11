defmodule Prismatic.Repo.Migrations.CreateMetaEvolutionTables do
  @moduledoc """
  Create database tables for Meta-Evolution tracking and monitoring.

  This migration creates the comprehensive database schema for tracking
  all meta-evolution activities including evolution runs, safety events,
  quality predictions, and performance metrics.

  ## Tables Created

  1. **evolution_runs**: Track evolution execution and results
  2. **evolution_improvements**: Individual improvement records
  3. **safety_events**: Safety violations and containment events
  4. **trinity_validations**: Trinity Gate validation results
  5. **quality_predictions**: AI quality predictions and outcomes
  6. **rollback_events**: Rollback execution tracking

  ## Performance Optimizations

  - UUID primary keys for distributed system compatibility
  - GIN indexes on JSONB columns for efficient querying
  - Partial indexes for active/recent records
  - B-tree indexes on timestamp columns for time-range queries
  """

  use Ecto.Migration

  def up do
    # Enable UUID extension
    execute("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"")

    # Create evolution_runs table
    create table(:evolution_runs, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(:type, :string,
        null: false,
        comment: "Type of evolution (autonomous, targeted, continuous)"
      )

      add(:target, :string, comment: "Target for targeted evolution (quality, performance, etc.)")
      add(:status, :string, null: false, default: "pending", comment: "Evolution status")
      add(:generation, :integer, null: false, default: 20)
      add(:safety_level, :string, null: false, default: "high")

      # Execution tracking
      add(:started_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :bigint)
      add(:triggered_by, :string, comment: "Who/what triggered this evolution")

      # Results and metrics
      add(:safety_score, :float)
      add(:quality_delta, :float)
      add(:performance_delta, :float)
      add(:technical_debt_reduction, :float)
      add(:improvements_count, :integer, default: 0)

      # Detailed results as JSONB
      add(:platform_analysis, :jsonb, comment: "Platform analysis results")
      add(:evolution_plan, :jsonb, comment: "Evolution plan details")
      add(:execution_results, :jsonb, comment: "Execution results and metrics")
      add(:trinity_validation, :jsonb, comment: "Trinity Gate validation results")
      add(:safety_validation, :jsonb, comment: "Safety validation results")
      add(:rollback_plan, :jsonb, comment: "Rollback plan if needed")

      # Error tracking
      add(:error_message, :text)
      add(:error_details, :jsonb)

      # Metadata
      add(:metadata, :jsonb, default: "{}")
      add(:options, :jsonb, default: "{}", comment: "Evolution options and configuration")

      timestamps(type: :utc_datetime_usec)
    end

    # Create evolution_improvements table
    create table(:evolution_improvements, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))

      add(:evolution_run_id, references(:evolution_runs, type: :uuid, on_delete: :delete_all),
        null: false
      )

      # Improvement details
      add(:improvement_type, :string,
        null: false,
        comment: "Type of improvement (code_refactor, dependency_update, etc.)"
      )

      add(:target_component, :string, comment: "Component or area improved")
      add(:description, :text, null: false)

      # Impact metrics
      add(:quality_impact, :float, default: 0.0)
      add(:performance_impact, :float, default: 0.0)
      add(:security_impact, :float, default: 0.0)
      add(:maintainability_impact, :float, default: 0.0)

      # Execution details
      add(:status, :string, null: false, default: "pending")
      add(:executed_at, :utc_datetime_usec)
      add(:execution_duration_ms, :integer)
      add(:rollback_possible, :boolean, default: true)

      # Detailed data
      add(:before_state, :jsonb, comment: "State before improvement")
      add(:after_state, :jsonb, comment: "State after improvement")
      add(:changes_applied, :jsonb, comment: "Specific changes made")
      add(:verification_results, :jsonb, comment: "Verification test results")

      # Error tracking
      add(:error_message, :text)
      add(:rollback_required, :boolean, default: false)

      # Metadata
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    # Create safety_events table
    create table(:safety_events, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:evolution_run_id, references(:evolution_runs, type: :uuid, on_delete: :nilify_all))

      # Event details
      add(:event_type, :string, null: false, comment: "Type of safety event")

      add(:severity, :string,
        null: false,
        comment: "Severity level (low, medium, high, critical)"
      )

      add(:safety_level_before, :string, comment: "Safety level before event")
      add(:safety_level_after, :string, comment: "Safety level after event")
      add(:containment_level, :integer, comment: "Containment level applied")

      # Event source and context
      add(:source_component, :string, comment: "Component that triggered the event")
      add(:violation_type, :string, comment: "Type of safety violation")
      add(:description, :text, null: false)
      add(:context, :jsonb, comment: "Event context and environment")

      # Response and resolution
      add(:response_taken, :string, comment: "Response action taken")
      add(:containment_activated, :boolean, default: false)
      add(:rollback_triggered, :boolean, default: false)
      add(:emergency_stop, :boolean, default: false)
      add(:resolved_at, :utc_datetime_usec)
      add(:resolution_method, :string)

      # Metrics
      add(:detection_time_ms, :integer, comment: "Time to detect the violation")
      add(:response_time_ms, :integer, comment: "Time to respond to the violation")
      add(:resolution_time_ms, :integer, comment: "Time to resolve the violation")

      # Detailed data
      add(:violation_details, :jsonb, comment: "Detailed violation information")
      add(:safety_metrics, :jsonb, comment: "Safety metrics at time of event")
      add(:system_state, :jsonb, comment: "System state snapshot")

      # Metadata
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    # Create trinity_validations table
    create table(:trinity_validations, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:evolution_run_id, references(:evolution_runs, type: :uuid, on_delete: :delete_all))

      # Validation details
      add(:validation_type, :string,
        null: false,
        comment: "Type of validation (evolution, change, pre_validation)"
      )

      add(:overall_status, :string, null: false, comment: "Overall validation status")
      add(:safety_score, :float, null: false)
      add(:confidence_level, :float)

      # Individual gate results
      add(:structural_status, :string, null: false)
      add(:structural_score, :float, null: false)
      add(:logical_status, :string, null: false)
      add(:logical_score, :float, null: false)
      add(:formal_status, :string, null: false)
      add(:formal_score, :float, null: false)
      add(:evolution_status, :string, null: false)
      add(:evolution_score, :float, null: false)

      # Validation execution metrics
      add(:validation_duration_ms, :integer)
      add(:checks_performed, :integer)
      add(:checks_passed, :integer)
      add(:checks_failed, :integer)
      add(:rollback_required, :boolean, default: false)

      # Detailed results
      add(:structural_details, :jsonb, comment: "Structural gate validation details")
      add(:logical_details, :jsonb, comment: "Logical gate validation details")
      add(:formal_details, :jsonb, comment: "Formal gate validation details")
      add(:evolution_details, :jsonb, comment: "Evolution gate validation details")
      add(:violations, :jsonb, comment: "Validation violations found")
      add(:recommendations, :jsonb, comment: "Recommendations from validation")

      # Context
      add(:validation_context, :jsonb, comment: "Context and configuration for validation")
      add(:system_snapshot, :jsonb, comment: "System state at time of validation")

      # Metadata
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    # Create quality_predictions table
    create table(:quality_predictions, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:evolution_run_id, references(:evolution_runs, type: :uuid, on_delete: :nilify_all))

      # Prediction details
      add(:prediction_model, :string, null: false, comment: "AI model used for prediction")

      add(:prediction_type, :string,
        null: false,
        comment: "Type of prediction (quality, performance, etc.)"
      )

      add(:confidence, :float, null: false)
      add(:risk_level, :string, null: false)
      add(:prediction_horizon_days, :integer, default: 30)

      # Predicted values
      add(:predicted_quality_score, :float)
      add(:predicted_performance_score, :float)
      add(:predicted_security_score, :float)
      add(:predicted_debt_score, :float)
      add(:predicted_improvement, :float)

      # Actual outcomes (filled after validation)
      add(:actual_quality_score, :float)
      add(:actual_performance_score, :float)
      add(:actual_security_score, :float)
      add(:actual_debt_score, :float)
      add(:actual_improvement, :float)
      add(:prediction_accuracy, :float)

      # Model information
      add(:model_version, :string)
      add(:training_date, :utc_datetime_usec)
      add(:model_accuracy, :float)
      add(:feature_importance, :jsonb)

      # Prediction context
      add(:historical_data_points, :integer)
      add(:baseline_metrics, :jsonb, comment: "Baseline metrics used for prediction")
      add(:environmental_factors, :jsonb, comment: "Environmental factors considered")
      add(:trend_analysis, :jsonb, comment: "Trend analysis results")

      # Risk factors and mitigation
      add(:risk_factors, :jsonb, comment: "Identified risk factors")
      add(:mitigation_strategies, :jsonb, comment: "Suggested mitigation strategies")
      add(:recommendations, :jsonb, comment: "Recommendations based on prediction")

      # Validation and outcomes
      add(:validated_at, :utc_datetime_usec)
      add(:prediction_outcome, :string, comment: "Actual outcome vs prediction")
      add(:lessons_learned, :jsonb, comment: "Lessons for model improvement")

      # Metadata
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    # Create rollback_events table
    create table(:rollback_events, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()"))
      add(:evolution_run_id, references(:evolution_runs, type: :uuid, on_delete: :delete_all))
      add(:safety_event_id, references(:safety_events, type: :uuid, on_delete: :nilify_all))

      # Rollback details
      add(:rollback_type, :string,
        null: false,
        comment: "Type of rollback (emergency, planned, validation_failure)"
      )

      add(:trigger_reason, :text, null: false)

      add(:rollback_scope, :string,
        null: false,
        comment: "Scope of rollback (full, partial, targeted)"
      )

      add(:rollback_strategy, :string, comment: "Strategy used for rollback")

      # Execution tracking
      add(:initiated_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)
      add(:initiated_by, :string, comment: "Who/what initiated the rollback")

      # Rollback metrics
      add(:status, :string, null: false, default: "initiated")
      add(:steps_total, :integer, comment: "Total rollback steps")
      add(:steps_completed, :integer, default: 0)
      add(:steps_failed, :integer, default: 0)
      add(:success_rate, :float)

      # State tracking
      add(:state_before_rollback, :jsonb, comment: "System state before rollback")
      add(:state_after_rollback, :jsonb, comment: "System state after rollback")
      add(:changes_reverted, :jsonb, comment: "Changes that were reverted")
      add(:verification_results, :jsonb, comment: "Post-rollback verification")

      # Impact assessment
      add(:data_loss, :boolean, default: false)
      add(:service_interruption_ms, :integer)
      add(:affected_components, :jsonb, comment: "Components affected by rollback")
      add(:business_impact, :string)
      add(:recovery_actions, :jsonb, comment: "Additional recovery actions taken")

      # Error tracking
      add(:errors_encountered, :jsonb, comment: "Errors during rollback execution")
      add(:partial_rollback_reason, :text)
      add(:manual_intervention_required, :boolean, default: false)

      # Lessons learned
      add(:root_cause_analysis, :text)
      add(:prevention_measures, :jsonb, comment: "Measures to prevent similar issues")
      add(:process_improvements, :jsonb, comment: "Process improvements identified")

      # Metadata
      add(:metadata, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes for performance

    # Evolution runs indexes
    create(index(:evolution_runs, [:status]))
    create(index(:evolution_runs, [:type]))
    create(index(:evolution_runs, [:started_at]))
    create(index(:evolution_runs, [:generation]))
    create(index(:evolution_runs, [:safety_level]))
    create(index(:evolution_runs, [:completed_at]))

    # Partial index for active runs
    create(
      index(:evolution_runs, [:id, :status],
        where: "status IN ('pending', 'analyzing', 'evolving', 'validating')",
        name: :evolution_runs_active_idx
      )
    )

    # GIN indexes for JSONB columns
    create(index(:evolution_runs, [:platform_analysis], using: :gin))
    create(index(:evolution_runs, [:execution_results], using: :gin))
    create(index(:evolution_runs, [:metadata], using: :gin))

    # Evolution improvements indexes
    create(index(:evolution_improvements, [:evolution_run_id]))
    create(index(:evolution_improvements, [:improvement_type]))
    create(index(:evolution_improvements, [:status]))
    create(index(:evolution_improvements, [:executed_at]))
    create(index(:evolution_improvements, [:metadata], using: :gin))

    # Safety events indexes
    create(index(:safety_events, [:evolution_run_id]))
    create(index(:safety_events, [:event_type]))
    create(index(:safety_events, [:severity]))
    create(index(:safety_events, [:inserted_at]))
    create(index(:safety_events, [:resolved_at]))

    # Partial index for unresolved events
    create(
      index(:safety_events, [:id, :severity],
        where: "resolved_at IS NULL",
        name: :safety_events_unresolved_idx
      )
    )

    # GIN indexes for JSONB columns
    create(index(:safety_events, [:violation_details], using: :gin))
    create(index(:safety_events, [:system_state], using: :gin))
    create(index(:safety_events, [:metadata], using: :gin))

    # Trinity validations indexes
    create(index(:trinity_validations, [:evolution_run_id]))
    create(index(:trinity_validations, [:validation_type]))
    create(index(:trinity_validations, [:overall_status]))
    create(index(:trinity_validations, [:safety_score]))
    create(index(:trinity_validations, [:inserted_at]))
    create(index(:trinity_validations, [:violations], using: :gin))
    create(index(:trinity_validations, [:metadata], using: :gin))

    # Quality predictions indexes
    create(index(:quality_predictions, [:evolution_run_id]))
    create(index(:quality_predictions, [:prediction_model]))
    create(index(:quality_predictions, [:prediction_type]))
    create(index(:quality_predictions, [:confidence]))
    create(index(:quality_predictions, [:risk_level]))
    create(index(:quality_predictions, [:inserted_at]))
    create(index(:quality_predictions, [:validated_at]))

    # Partial index for unvalidated predictions
    create(
      index(:quality_predictions, [:id, :prediction_type],
        where: "validated_at IS NULL",
        name: :quality_predictions_unvalidated_idx
      )
    )

    # GIN indexes for JSONB columns
    create(index(:quality_predictions, [:risk_factors], using: :gin))
    create(index(:quality_predictions, [:recommendations], using: :gin))
    create(index(:quality_predictions, [:metadata], using: :gin))

    # Rollback events indexes
    create(index(:rollback_events, [:evolution_run_id]))
    create(index(:rollback_events, [:safety_event_id]))
    create(index(:rollback_events, [:rollback_type]))
    create(index(:rollback_events, [:status]))
    create(index(:rollback_events, [:initiated_at]))
    create(index(:rollback_events, [:completed_at]))
    create(index(:rollback_events, [:changes_reverted], using: :gin))
    create(index(:rollback_events, [:metadata], using: :gin))

    # Composite indexes for common queries
    create(index(:evolution_runs, [:type, :status, :started_at]))
    create(index(:safety_events, [:severity, :event_type, :inserted_at]))
    create(index(:quality_predictions, [:prediction_model, :prediction_type, :confidence]))

    # Create comments on tables
    execute("""
    COMMENT ON TABLE evolution_runs IS 'Track meta-evolution execution and results'
    """)

    execute("""
    COMMENT ON TABLE evolution_improvements IS 'Individual improvements applied during evolution'
    """)

    execute("""
    COMMENT ON TABLE safety_events IS 'Safety violations and containment events'
    """)

    execute("""
    COMMENT ON TABLE trinity_validations IS 'Trinity Gate validation results and details'
    """)

    execute("""
    COMMENT ON TABLE quality_predictions IS 'AI quality predictions and validation outcomes'
    """)

    execute("""
    COMMENT ON TABLE rollback_events IS 'Rollback execution tracking and analysis'
    """)
  end

  def down do
    # Drop indexes first
    drop_if_exists(index(:rollback_events, [:metadata], using: :gin))
    drop_if_exists(index(:rollback_events, [:changes_reverted], using: :gin))
    drop_if_exists(index(:rollback_events, [:completed_at]))
    drop_if_exists(index(:rollback_events, [:initiated_at]))
    drop_if_exists(index(:rollback_events, [:status]))
    drop_if_exists(index(:rollback_events, [:rollback_type]))
    drop_if_exists(index(:rollback_events, [:safety_event_id]))
    drop_if_exists(index(:rollback_events, [:evolution_run_id]))

    drop_if_exists(index(:quality_predictions, [:metadata], using: :gin))
    drop_if_exists(index(:quality_predictions, [:recommendations], using: :gin))
    drop_if_exists(index(:quality_predictions, [:risk_factors], using: :gin))
    drop_if_exists(index(:quality_predictions, [:validated_at]))
    drop_if_exists(index(:quality_predictions, [:inserted_at]))
    drop_if_exists(index(:quality_predictions, [:risk_level]))
    drop_if_exists(index(:quality_predictions, [:confidence]))
    drop_if_exists(index(:quality_predictions, [:prediction_type]))
    drop_if_exists(index(:quality_predictions, [:prediction_model]))
    drop_if_exists(index(:quality_predictions, [:evolution_run_id]))

    drop_if_exists(index(:trinity_validations, [:metadata], using: :gin))
    drop_if_exists(index(:trinity_validations, [:violations], using: :gin))
    drop_if_exists(index(:trinity_validations, [:inserted_at]))
    drop_if_exists(index(:trinity_validations, [:safety_score]))
    drop_if_exists(index(:trinity_validations, [:overall_status]))
    drop_if_exists(index(:trinity_validations, [:validation_type]))
    drop_if_exists(index(:trinity_validations, [:evolution_run_id]))

    drop_if_exists(index(:safety_events, [:metadata], using: :gin))
    drop_if_exists(index(:safety_events, [:system_state], using: :gin))
    drop_if_exists(index(:safety_events, [:violation_details], using: :gin))
    drop_if_exists(index(:safety_events, [:resolved_at]))
    drop_if_exists(index(:safety_events, [:inserted_at]))
    drop_if_exists(index(:safety_events, [:severity]))
    drop_if_exists(index(:safety_events, [:event_type]))
    drop_if_exists(index(:safety_events, [:evolution_run_id]))

    drop_if_exists(index(:evolution_improvements, [:metadata], using: :gin))
    drop_if_exists(index(:evolution_improvements, [:executed_at]))
    drop_if_exists(index(:evolution_improvements, [:status]))
    drop_if_exists(index(:evolution_improvements, [:improvement_type]))
    drop_if_exists(index(:evolution_improvements, [:evolution_run_id]))

    drop_if_exists(index(:evolution_runs, [:metadata], using: :gin))
    drop_if_exists(index(:evolution_runs, [:execution_results], using: :gin))
    drop_if_exists(index(:evolution_runs, [:platform_analysis], using: :gin))
    drop_if_exists(index(:evolution_runs, [:completed_at]))
    drop_if_exists(index(:evolution_runs, [:safety_level]))
    drop_if_exists(index(:evolution_runs, [:generation]))
    drop_if_exists(index(:evolution_runs, [:started_at]))
    drop_if_exists(index(:evolution_runs, [:type]))
    drop_if_exists(index(:evolution_runs, [:status]))

    # Drop partial and composite indexes
    drop_if_exists(index(:evolution_runs, [:id, :status], name: :evolution_runs_active_idx))
    drop_if_exists(index(:safety_events, [:id, :severity], name: :safety_events_unresolved_idx))

    drop_if_exists(
      index(:quality_predictions, [:id, :prediction_type],
        name: :quality_predictions_unvalidated_idx
      )
    )

    drop_if_exists(index(:evolution_runs, [:type, :status, :started_at]))
    drop_if_exists(index(:safety_events, [:severity, :event_type, :inserted_at]))

    drop_if_exists(
      index(:quality_predictions, [:prediction_model, :prediction_type, :confidence])
    )

    # Drop tables in reverse dependency order
    drop_if_exists(table(:rollback_events))
    drop_if_exists(table(:quality_predictions))
    drop_if_exists(table(:trinity_validations))
    drop_if_exists(table(:safety_events))
    drop_if_exists(table(:evolution_improvements))
    drop_if_exists(table(:evolution_runs))
  end
end
