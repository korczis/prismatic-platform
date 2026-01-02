defmodule PrismaticIrPvm.Schemas.TrainingDataset do
  @moduledoc """
  Ecto schema for storing historical session data used for ML model training.

  Aggregates features and outcomes from completed sessions for training
  prediction models. Tracks dataset versions and quality.

  ## Fields

  - `dataset_name` - Human-readable dataset name
  - `dataset_version` - Semantic version
  - `dataset_type` - Type of data (session_outcomes, quality_metrics, timeline_data, resource_usage)
  - `session_ids` - Array of session IDs included in dataset
  - `feature_data` - Extracted features for training (JSONB array)
  - `label_data` - Target labels/outcomes (JSONB array)
  - `dataset_size` - Number of samples
  - `train_split` - Training set size
  - `validation_split` - Validation set size
  - `test_split` - Test set size
  - `feature_statistics` - Statistical summary of features (JSONB)
  - `data_quality_score` - Dataset quality score (0.0-1.0)
  - `collection_start_date` - Start date of data collection
  - `collection_end_date` - End date of data collection
  - `preprocessing_steps` - Applied preprocessing (JSONB array)
  - `status` - Dataset status (collecting, ready, deprecated)
  - `metadata` - Additional metadata

  ## Examples

      iex> changeset = TrainingDataset.changeset(%TrainingDataset{}, %{
      ...>   dataset_name: "session_success_dataset_v1",
      ...>   dataset_version: "1.0.0",
      ...>   dataset_type: "session_outcomes",
      ...>   dataset_size: 500,
      ...>   train_split: 350,
      ...>   validation_split: 75,
      ...>   test_split: 75,
      ...>   status: "ready"
      ...> })
      iex> changeset.valid?
      true

  Implements STEROID 3: Predictive Intelligence Engine - Training Data Management
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          dataset_name: String.t(),
          dataset_version: String.t(),
          dataset_type: String.t(),
          session_ids: [String.t()],
          feature_data: [map()],
          label_data: [map()],
          dataset_size: integer(),
          train_split: integer() | nil,
          validation_split: integer() | nil,
          test_split: integer() | nil,
          feature_statistics: map(),
          data_quality_score: float() | nil,
          collection_start_date: Date.t() | nil,
          collection_end_date: Date.t() | nil,
          preprocessing_steps: [map()],
          status: String.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "training_datasets" do
    field :dataset_name, :string
    field :dataset_version, :string
    field :dataset_type, :string
    field :session_ids, {:array, :string}, default: []
    field :feature_data, {:array, :map}, default: []
    field :label_data, {:array, :map}, default: []
    field :dataset_size, :integer, default: 0
    field :train_split, :integer
    field :validation_split, :integer
    field :test_split, :integer
    field :feature_statistics, :map, default: %{}
    field :data_quality_score, :float
    field :collection_start_date, :date
    field :collection_end_date, :date
    field :preprocessing_steps, {:array, :map}, default: []
    field :status, :string, default: "collecting"
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for training dataset.

  ## Required Fields

  - `dataset_name`
  - `dataset_version`
  - `dataset_type`

  ## Optional Fields

  - `session_ids`
  - `feature_data`
  - `label_data`
  - `dataset_size`
  - `train_split`
  - `validation_split`
  - `test_split`
  - `feature_statistics`
  - `data_quality_score` (0.0-1.0)
  - `collection_start_date`
  - `collection_end_date`
  - `preprocessing_steps`
  - `status`
  - `metadata`
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.TrainingDataset.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.TrainingDataset.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.TrainingDataset.changeset(arg_3, %{})
    result
  """
  def changeset(dataset, attrs) do
    dataset
    |> cast(attrs, [
      :dataset_name,
      :dataset_version,
      :dataset_type,
      :session_ids,
      :feature_data,
      :label_data,
      :dataset_size,
      :train_split,
      :validation_split,
      :test_split,
      :feature_statistics,
      :data_quality_score,
      :collection_start_date,
      :collection_end_date,
      :preprocessing_steps,
      :status,
      :metadata
    ])
    |> validate_required([:dataset_name, :dataset_version, :dataset_type])
    |> validate_inclusion(:dataset_type, [
      "session_outcomes",
      "quality_metrics",
      "timeline_data",
      "resource_usage",
      "agent_performance"
    ])
    |> validate_inclusion(:status, ["collecting", "ready", "deprecated"])
    |> validate_number(:data_quality_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:dataset_size, greater_than_or_equal_to: 0)
    |> validate_splits()
    |> unique_constraint([:dataset_name, :dataset_version])
  end

  @doc """
  Adds a session to the dataset.
  """
  @spec add_session_changeset(t(), String.t(), map(), map()) :: Ecto.Changeset.t()
  @doc """
  Adds session changeset given dataset and given session id and given features and given labels.

    iex> PrismaticIrPvm.Schemas.TrainingDataset.add_session_changeset(arg_1, "id_1", arg_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.TrainingDataset.add_session_changeset(arg_2, "id_2", arg_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.TrainingDataset.add_session_changeset(arg_3, "id_3", arg_3, arg_3)
    result
  """
  def add_session_changeset(dataset, session_id, features, labels) do
    current_session_ids = dataset.session_ids || []
    current_features = dataset.feature_data || []
    current_labels = dataset.label_data || []

    attrs = %{
      session_ids: [session_id | current_session_ids],
      feature_data: [features | current_features],
      label_data: [labels | current_labels],
      dataset_size: length(current_session_ids) + 1
    }

    dataset
    |> cast(attrs, [:session_ids, :feature_data, :label_data, :dataset_size])
  end

  # Private Functions

  defp validate_splits(changeset) do
    dataset_size = get_field(changeset, :dataset_size) || 0
    train = get_field(changeset, :train_split)
    validation = get_field(changeset, :validation_split)
    test = get_field(changeset, :test_split)

    if train || validation || test do
      total_split = (train || 0) + (validation || 0) + (test || 0)

      if total_split != dataset_size && dataset_size > 0 do
        add_error(
          changeset,
          :dataset_size,
          "Train/validation/test splits must sum to dataset_size"
        )
      else
        changeset
      end
    else
      changeset
    end
  end
end
