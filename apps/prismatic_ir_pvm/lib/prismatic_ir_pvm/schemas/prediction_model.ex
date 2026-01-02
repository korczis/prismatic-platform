defmodule PrismaticIrPvm.Schemas.PredictionModel do
  @moduledoc """
  Ecto schema for storing trained ML prediction models.

  Stores machine learning models trained on historical session data for:
  - Session outcome prediction (success/failure probability)
  - Quality score prediction
  - Timeline estimation
  - Resource requirement prediction
  - Agent selection optimization

  ## Fields

  - `model_name` - Human-readable model name (e.g., "session_success_predictor_v1")
  - `model_type` - Type of prediction (session_success, quality_prediction, timeline_estimation, resource_allocation, agent_selection)
  - `model_version` - Semantic version (e.g., "1.0.0")
  - `algorithm` - ML algorithm used (decision_tree, linear_regression, random_forest, neural_network, ensemble)
  - `model_data` - Serialized model weights/parameters (JSONB for flexibility)
  - `feature_schema` - Schema defining input features (JSONB)
  - `training_dataset_size` - Number of training samples
  - `validation_accuracy` - Model accuracy on validation set (0.0-1.0)
  - `training_metrics` - Comprehensive training metrics (JSONB)
  - `hyperparameters` - Model hyperparameters used during training (JSONB)
  - `status` - Model status (training, trained, deployed, deprecated, failed)
  - `trained_at` - When model training completed
  - `deployed_at` - When model was deployed to production
  - `metadata` - Additional metadata (training time, hardware used, etc.)

  ## Examples

      iex> changeset = PredictionModel.changeset(%PredictionModel{}, %{
      ...>   model_name: "session_success_predictor_v1",
      ...>   model_type: "session_success",
      ...>   model_version: "1.0.0",
      ...>   algorithm: "decision_tree",
      ...>   training_dataset_size: 500,
      ...>   validation_accuracy: 0.87,
      ...>   status: "trained"
      ...> })
      iex> changeset.valid?
      true

  Implements STEROID 3: Predictive Intelligence Engine - ML Infrastructure
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          model_name: String.t(),
          model_type: String.t(),
          model_version: String.t(),
          algorithm: String.t(),
          model_data: map(),
          feature_schema: map(),
          training_dataset_size: integer(),
          validation_accuracy: float() | nil,
          training_metrics: map(),
          hyperparameters: map(),
          status: String.t(),
          trained_at: DateTime.t() | nil,
          deployed_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "prediction_models" do
    field :model_name, :string
    field :model_type, :string
    field :model_version, :string
    field :algorithm, :string
    field :model_data, :map, default: %{}
    field :feature_schema, :map, default: %{}
    field :training_dataset_size, :integer
    field :validation_accuracy, :float
    field :training_metrics, :map, default: %{}
    field :hyperparameters, :map, default: %{}
    field :status, :string, default: "training"
    field :trained_at, :utc_datetime_usec
    field :deployed_at, :utc_datetime_usec
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for prediction model.

  ## Required Fields

  - `model_name`
  - `model_type`
  - `model_version`
  - `algorithm`

  ## Optional Fields

  - `model_data`
  - `feature_schema`
  - `training_dataset_size`
  - `validation_accuracy` (0.0-1.0)
  - `training_metrics`
  - `hyperparameters`
  - `status`
  - `trained_at`
  - `deployed_at`
  - `metadata`
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.PredictionModel.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.changeset(arg_3, %{})
    result
  """
  def changeset(model, attrs) do
    model
    |> cast(attrs, [
      :model_name,
      :model_type,
      :model_version,
      :algorithm,
      :model_data,
      :feature_schema,
      :training_dataset_size,
      :validation_accuracy,
      :training_metrics,
      :hyperparameters,
      :status,
      :trained_at,
      :deployed_at,
      :metadata
    ])
    |> validate_required([:model_name, :model_type, :model_version, :algorithm])
    |> validate_inclusion(:model_type, [
      "session_success",
      "quality_prediction",
      "timeline_estimation",
      "resource_allocation",
      "agent_selection"
    ])
    |> validate_inclusion(:algorithm, [
      "decision_tree",
      "linear_regression",
      "random_forest",
      "neural_network",
      "ensemble",
      "gradient_boosting"
    ])
    |> validate_inclusion(:status, [
      "training",
      "trained",
      "deployed",
      "deprecated",
      "failed"
    ])
    |> validate_number(:validation_accuracy,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:training_dataset_size, greater_than: 0, allow_nil: true)
    |> unique_constraint([:model_name, :model_version])
  end

  @doc """
  Creates a changeset for deploying a model to production.
  """
  @spec deploy_changeset(t()) :: Ecto.Changeset.t()
  @doc """
  Executes deploy changeset.

    iex> PrismaticIrPvm.Schemas.PredictionModel.deploy_changeset(arg_1)
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.deploy_changeset(arg_2)
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.deploy_changeset(arg_3)
    result
  """
  def deploy_changeset(model) do
    model
    |> cast(%{status: "deployed", deployed_at: DateTime.utc_now() |> DateTime.truncate(:second)}, [
      :status,
      :deployed_at
    ])
    |> validate_required([:status, :deployed_at])
  end

  @doc """
  Creates a changeset for deprecating a model.
  """
  @spec deprecate_changeset(t()) :: Ecto.Changeset.t()
  @doc """
  Executes deprecate changeset.

    iex> PrismaticIrPvm.Schemas.PredictionModel.deprecate_changeset(arg_1)
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.deprecate_changeset(arg_2)
    result

    iex> PrismaticIrPvm.Schemas.PredictionModel.deprecate_changeset(arg_3)
    result
  """
  def deprecate_changeset(model) do
    model
    |> cast(%{status: "deprecated"}, [:status])
    |> validate_required([:status])
  end
end
