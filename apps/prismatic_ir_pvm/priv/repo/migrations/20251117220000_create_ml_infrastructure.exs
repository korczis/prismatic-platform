defmodule PrismaticIrPvm.Repo.Migrations.CreateMlInfrastructure do
  @moduledoc """
  Creates ML infrastructure tables for STEROID 3: Predictive Intelligence Engine.

  Tables created:
  - prediction_models: Stores trained ML models
  - prediction_results: Tracks predictions and accuracy
  - training_datasets: Manages training data
  - model_performance: Monitors model performance over time
  """
  use Ecto.Migration

  def up do
    # Create prediction_models table
    create table(:prediction_models, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :model_name, :string, null: false
      add :model_type, :string, null: false
      add :model_version, :string, null: false
      add :algorithm, :string, null: false
      add :model_data, :jsonb, default: "{}", null: false
      add :feature_schema, :jsonb, default: "{}", null: false
      add :training_dataset_size, :integer
      add :validation_accuracy, :float
      add :training_metrics, :jsonb, default: "{}", null: false
      add :hyperparameters, :jsonb, default: "{}", null: false
      add :status, :string, default: "training", null: false
      add :trained_at, :utc_datetime_usec
      add :deployed_at, :utc_datetime_usec
      add :metadata, :jsonb, default: "{}", null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:prediction_models, [:model_name, :model_version], unique: true)
    create index(:prediction_models, [:model_type])
    create index(:prediction_models, [:status])
    create index(:prediction_models, [:algorithm])
    create index(:prediction_models, [:trained_at])

    execute """
    ALTER TABLE prediction_models ADD CONSTRAINT valid_model_type
      CHECK (model_type IN ('session_success', 'quality_prediction', 'timeline_estimation', 'resource_allocation', 'agent_selection'))
    """

    execute """
    ALTER TABLE prediction_models ADD CONSTRAINT valid_algorithm
      CHECK (algorithm IN ('decision_tree', 'linear_regression', 'random_forest', 'neural_network', 'ensemble', 'gradient_boosting'))
    """

    execute """
    ALTER TABLE prediction_models ADD CONSTRAINT valid_status
      CHECK (status IN ('training', 'trained', 'deployed', 'deprecated', 'failed'))
    """

    execute """
    ALTER TABLE prediction_models ADD CONSTRAINT valid_validation_accuracy
      CHECK (validation_accuracy IS NULL OR (validation_accuracy >= 0 AND validation_accuracy <= 1))
    """

    # Create training_datasets table
    create table(:training_datasets, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :dataset_name, :string, null: false
      add :dataset_version, :string, null: false
      add :dataset_type, :string, null: false
      add :session_ids, {:array, :string}, default: [], null: false
      add :feature_data, {:array, :jsonb}, default: [], null: false
      add :label_data, {:array, :jsonb}, default: [], null: false
      add :dataset_size, :integer, default: 0, null: false
      add :train_split, :integer
      add :validation_split, :integer
      add :test_split, :integer
      add :feature_statistics, :jsonb, default: "{}", null: false
      add :data_quality_score, :float
      add :collection_start_date, :date
      add :collection_end_date, :date
      add :preprocessing_steps, {:array, :jsonb}, default: [], null: false
      add :status, :string, default: "collecting", null: false
      add :metadata, :jsonb, default: "{}", null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:training_datasets, [:dataset_name, :dataset_version], unique: true)
    create index(:training_datasets, [:dataset_type])
    create index(:training_datasets, [:status])
    create index(:training_datasets, [:collection_start_date])
    create index(:training_datasets, [:collection_end_date])

    execute """
    ALTER TABLE training_datasets ADD CONSTRAINT valid_dataset_type
      CHECK (dataset_type IN ('session_outcomes', 'quality_metrics', 'timeline_data', 'resource_usage', 'agent_performance'))
    """

    execute """
    ALTER TABLE training_datasets ADD CONSTRAINT valid_dataset_status
      CHECK (status IN ('collecting', 'ready', 'deprecated'))
    """

    execute """
    ALTER TABLE training_datasets ADD CONSTRAINT valid_data_quality_score
      CHECK (data_quality_score IS NULL OR (data_quality_score >= 0 AND data_quality_score <= 1))
    """

    execute """
    ALTER TABLE training_datasets ADD CONSTRAINT positive_dataset_size
      CHECK (dataset_size >= 0)
    """

    # Create prediction_results table
    create table(:prediction_results, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :session_id, :string
      add :model_id, references(:prediction_models, type: :uuid, on_delete: :restrict), null: false
      add :prediction_type, :string, null: false
      add :input_features, :jsonb, default: "{}", null: false
      add :predicted_outcome, :jsonb, default: "{}", null: false
      add :actual_outcome, :jsonb
      add :confidence_score, :float, null: false
      add :prediction_probabilities, :jsonb, default: "{}", null: false
      add :prediction_metadata, :jsonb, default: "{}", null: false
      add :was_accurate, :boolean
      add :accuracy_score, :float
      add :predicted_at, :utc_datetime_usec, null: false
      add :verified_at, :utc_datetime_usec
      add :feedback, :text
      add :metadata, :jsonb, default: "{}", null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:prediction_results, [:model_id])
    create index(:prediction_results, [:session_id])
    create index(:prediction_results, [:prediction_type])
    create index(:prediction_results, [:predicted_at])
    create index(:prediction_results, [:verified_at])
    create index(:prediction_results, [:was_accurate])

    execute """
    ALTER TABLE prediction_results ADD CONSTRAINT valid_confidence_score
      CHECK (confidence_score >= 0 AND confidence_score <= 1)
    """

    execute """
    ALTER TABLE prediction_results ADD CONSTRAINT valid_accuracy_score
      CHECK (accuracy_score IS NULL OR (accuracy_score >= 0 AND accuracy_score <= 1))
    """

    # Create model_performance table
    create table(:model_performance, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :model_id, references(:prediction_models, type: :uuid, on_delete: :restrict), null: false
      add :measurement_date, :date, null: false
      add :total_predictions, :integer, default: 0, null: false
      add :accurate_predictions, :integer, default: 0, null: false
      add :overall_accuracy, :float
      add :precision, :float
      add :recall, :float
      add :f1_score, :float
      add :confidence_calibration, :float
      add :prediction_distribution, :jsonb, default: "{}", null: false
      add :error_analysis, :jsonb, default: "{}", null: false
      add :performance_trends, :jsonb, default: "{}", null: false
      add :drift_detected, :boolean, default: false, null: false
      add :drift_score, :float
      add :retraining_recommended, :boolean, default: false, null: false
      add :retraining_priority, :string
      add :metadata, :jsonb, default: "{}", null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:model_performance, [:model_id])
    create index(:model_performance, [:measurement_date])
    create index(:model_performance, [:retraining_recommended])
    create index(:model_performance, [:retraining_priority])
    create index(:model_performance, [:drift_detected])
    create unique_index(:model_performance, [:model_id, :measurement_date])

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_overall_accuracy
      CHECK (overall_accuracy IS NULL OR (overall_accuracy >= 0 AND overall_accuracy <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_precision
      CHECK (precision IS NULL OR (precision >= 0 AND precision <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_recall
      CHECK (recall IS NULL OR (recall >= 0 AND recall <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_f1_score
      CHECK (f1_score IS NULL OR (f1_score >= 0 AND f1_score <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_confidence_calibration
      CHECK (confidence_calibration IS NULL OR (confidence_calibration >= 0 AND confidence_calibration <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_drift_score
      CHECK (drift_score IS NULL OR (drift_score >= 0 AND drift_score <= 1))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT valid_retraining_priority
      CHECK (retraining_priority IS NULL OR retraining_priority IN ('low', 'medium', 'high', 'critical'))
    """

    execute """
    ALTER TABLE model_performance ADD CONSTRAINT positive_predictions
      CHECK (total_predictions >= 0 AND accurate_predictions >= 0 AND accurate_predictions <= total_predictions)
    """
  end

  def down do
    drop table(:model_performance)
    drop table(:prediction_results)
    drop table(:training_datasets)
    drop table(:prediction_models)
  end
end
