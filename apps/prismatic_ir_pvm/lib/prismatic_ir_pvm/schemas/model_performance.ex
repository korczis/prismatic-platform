defmodule PrismaticIrPvm.Schemas.ModelPerformance do
  @moduledoc """
  Ecto schema for tracking ML model performance metrics over time.

  Monitors deployed model accuracy, tracks performance degradation,
  and triggers retraining when needed.

  ## Fields

  - `model_id` - Reference to prediction model
  - `measurement_date` - Date of measurement
  - `total_predictions` - Total predictions made
  - `accurate_predictions` - Number of accurate predictions
  - `overall_accuracy` - Overall accuracy rate (0.0-1.0)
  - `precision` - Precision metric (0.0-1.0)
  - `recall` - Recall metric (0.0-1.0)
  - `f1_score` - F1 score (0.0-1.0)
  - `confidence_calibration` - How well calibrated confidence scores are (0.0-1.0)
  - `prediction_distribution` - Distribution of predictions (JSONB)
  - `error_analysis` - Analysis of prediction errors (JSONB)
  - `performance_trends` - Performance over time (JSONB)
  - `drift_detected` - Whether data drift was detected
  - `drift_score` - Magnitude of drift (0.0-1.0)
  - `retraining_recommended` - Whether retraining is recommended
  - `retraining_priority` - Priority for retraining (low, medium, high, critical)
  - `metadata` - Additional metadata

  ## Examples

      iex> changeset = ModelPerformance.changeset(%ModelPerformance{}, %{
      ...>   model_id: "model-uuid-123",
      ...>   measurement_date: ~D[2025-11-17],
      ...>   total_predictions: 100,
      ...>   accurate_predictions: 87,
      ...>   overall_accuracy: 0.87,
      ...>   drift_detected: false
      ...> })
      iex> changeset.valid?
      true

  Implements STEROID 3: Predictive Intelligence Engine - Performance Monitoring
  """
  use Ecto.Schema
  import Ecto.Changeset
  alias PrismaticIrPvm.Schemas.PredictionModel

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          model_id: Ecto.UUID.t(),
          measurement_date: Date.t(),
          total_predictions: integer(),
          accurate_predictions: integer(),
          overall_accuracy: float(),
          precision: float() | nil,
          recall: float() | nil,
          f1_score: float() | nil,
          confidence_calibration: float() | nil,
          prediction_distribution: map(),
          error_analysis: map(),
          performance_trends: map(),
          drift_detected: boolean(),
          drift_score: float() | nil,
          retraining_recommended: boolean(),
          retraining_priority: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "model_performance" do
    belongs_to :model, PredictionModel
    field :measurement_date, :date
    field :total_predictions, :integer, default: 0
    field :accurate_predictions, :integer, default: 0
    field :overall_accuracy, :float
    field :precision, :float
    field :recall, :float
    field :f1_score, :float
    field :confidence_calibration, :float
    field :prediction_distribution, :map, default: %{}
    field :error_analysis, :map, default: %{}
    field :performance_trends, :map, default: %{}
    field :drift_detected, :boolean, default: false
    field :drift_score, :float
    field :retraining_recommended, :boolean, default: false
    field :retraining_priority, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for model performance.

  ## Required Fields

  - `model_id`
  - `measurement_date`
  - `total_predictions`
  - `accurate_predictions`

  ## Optional Fields

  - `overall_accuracy` (auto-calculated)
  - `precision`
  - `recall`
  - `f1_score`
  - `confidence_calibration`
  - `prediction_distribution`
  - `error_analysis`
  - `performance_trends`
  - `drift_detected`
  - `drift_score`
  - `retraining_recommended`
  - `retraining_priority`
  - `metadata`
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.ModelPerformance.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.ModelPerformance.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.ModelPerformance.changeset(arg_3, %{})
    result
  """
  def changeset(performance, attrs) do
    performance
    |> cast(attrs, [
      :model_id,
      :measurement_date,
      :total_predictions,
      :accurate_predictions,
      :overall_accuracy,
      :precision,
      :recall,
      :f1_score,
      :confidence_calibration,
      :prediction_distribution,
      :error_analysis,
      :performance_trends,
      :drift_detected,
      :drift_score,
      :retraining_recommended,
      :retraining_priority,
      :metadata
    ])
    |> validate_required([:model_id, :measurement_date, :total_predictions, :accurate_predictions])
    |> calculate_accuracy()
    |> validate_metrics()
    |> check_retraining_needed()
    |> foreign_key_constraint(:model_id)
  end

  # Private Functions

  defp calculate_accuracy(changeset) do
    total = get_field(changeset, :total_predictions)
    accurate = get_field(changeset, :accurate_predictions)

    if total && accurate && total > 0 do
      accuracy = accurate / total
      put_change(changeset, :overall_accuracy, accuracy)
    else
      changeset
    end
  end

  defp validate_metrics(changeset) do
    changeset
    |> validate_number(:overall_accuracy,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:precision,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:recall,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:f1_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:confidence_calibration,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:drift_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_inclusion(:retraining_priority, ["low", "medium", "high", "critical"], allow_nil: true)
  end

  defp check_retraining_needed(changeset) do
    accuracy = get_field(changeset, :overall_accuracy)
    drift_detected = get_field(changeset, :drift_detected)
    drift_score = get_field(changeset, :drift_score)

    cond do
      # Critical: accuracy < 0.6 or severe drift
      accuracy && accuracy < 0.6 ->
        changeset
        |> put_change(:retraining_recommended, true)
        |> put_change(:retraining_priority, "critical")

      # High priority: accuracy < 0.75 or moderate drift
      accuracy && accuracy < 0.75 ->
        changeset
        |> put_change(:retraining_recommended, true)
        |> put_change(:retraining_priority, "high")

      # Medium priority: drift detected
      drift_detected && drift_score && drift_score > 0.5 ->
        changeset
        |> put_change(:retraining_recommended, true)
        |> put_change(:retraining_priority, "medium")

      # Low priority: slight accuracy degradation
      accuracy && accuracy < 0.85 ->
        changeset
        |> put_change(:retraining_recommended, true)
        |> put_change(:retraining_priority, "low")

      true ->
        changeset
    end
  end
end
