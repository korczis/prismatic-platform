defmodule PrismaticIrPvm.Schemas.PredictionResult do
  @moduledoc """
  Ecto schema for storing prediction results and tracking accuracy.

  Stores individual predictions made by ML models along with actual outcomes
  for continuous model performance monitoring and improvement.

  ## Fields

  - `session_id` - Reference to session metadata (optional - for session predictions)
  - `model_id` - Reference to prediction model used
  - `prediction_type` - Type of prediction made
  - `input_features` - Features used for prediction (JSONB)
  - `predicted_outcome` - Model's prediction (JSONB - flexible for different types)
  - `actual_outcome` - Actual outcome (JSONB - set after completion)
  - `confidence_score` - Model's confidence in prediction (0.0-1.0)
  - `prediction_probabilities` - Class probabilities (JSONB)
  - `prediction_metadata` - Additional prediction context (JSONB)
  - `was_accurate` - Whether prediction was accurate (boolean, null until verified)
  - `accuracy_score` - How accurate the prediction was (0.0-1.0, null until verified)
  - `predicted_at` - When prediction was made
  - `verified_at` - When actual outcome was recorded
  - `feedback` - Human feedback on prediction quality (optional)
  - `metadata` - Additional metadata

  ## Examples

      iex> changeset = PredictionResult.changeset(%PredictionResult{}, %{
      ...>   session_id: "session-uuid-123",
      ...>   model_id: "model-uuid-456",
      ...>   prediction_type: "session_success",
      ...>   input_features: %{quality_score: 85, complexity: "moderate"},
      ...>   predicted_outcome: %{success: true, probability: 0.87},
      ...>   confidence_score: 0.87
      ...> })
      iex> changeset.valid?
      true

  Implements STEROID 3: Predictive Intelligence Engine - Prediction Tracking
  """
  use Ecto.Schema
  import Ecto.Changeset
  alias PrismaticIrPvm.Schemas.PredictionModel

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_id: String.t() | nil,
          model_id: Ecto.UUID.t(),
          prediction_type: String.t(),
          input_features: map(),
          predicted_outcome: map(),
          actual_outcome: map() | nil,
          confidence_score: float(),
          prediction_probabilities: map(),
          prediction_metadata: map(),
          was_accurate: boolean() | nil,
          accuracy_score: float() | nil,
          predicted_at: DateTime.t(),
          verified_at: DateTime.t() | nil,
          feedback: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "prediction_results" do
    field :session_id, :string
    belongs_to :model, PredictionModel
    field :prediction_type, :string
    field :input_features, :map, default: %{}
    field :predicted_outcome, :map, default: %{}
    field :actual_outcome, :map
    field :confidence_score, :float
    field :prediction_probabilities, :map, default: %{}
    field :prediction_metadata, :map, default: %{}
    field :was_accurate, :boolean
    field :accuracy_score, :float
    field :predicted_at, :utc_datetime_usec
    field :verified_at, :utc_datetime_usec
    field :feedback, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for prediction result.

  ## Required Fields

  - `model_id`
  - `prediction_type`
  - `input_features`
  - `predicted_outcome`
  - `confidence_score`

  ## Optional Fields

  - `session_id`
  - `actual_outcome`
  - `prediction_probabilities`
  - `prediction_metadata`
  - `was_accurate`
  - `accuracy_score`
  - `predicted_at` (defaults to now)
  - `verified_at`
  - `feedback`
  - `metadata`
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.PredictionResult.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionResult.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionResult.changeset(arg_3, %{})
    result
  """
  def changeset(result, attrs) do
    result
    |> cast(attrs, [
      :session_id,
      :model_id,
      :prediction_type,
      :input_features,
      :predicted_outcome,
      :actual_outcome,
      :confidence_score,
      :prediction_probabilities,
      :prediction_metadata,
      :was_accurate,
      :accuracy_score,
      :predicted_at,
      :verified_at,
      :feedback,
      :metadata
    ])
    |> validate_required([:model_id, :prediction_type, :input_features, :predicted_outcome, :confidence_score])
    |> put_predicted_at()
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:accuracy_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> foreign_key_constraint(:model_id)
  end

  @doc """
  Creates a changeset for recording actual outcome and verifying prediction.
  """
  @spec verification_changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes verification changeset.

    iex> PrismaticIrPvm.Schemas.PredictionResult.verification_changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionResult.verification_changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.PredictionResult.verification_changeset(arg_3, %{})
    result
  """
  def verification_changeset(result, attrs) do
    result
    |> cast(attrs, [:actual_outcome, :was_accurate, :accuracy_score, :verified_at, :feedback])
    |> validate_required([:actual_outcome])
    |> put_verified_at()
    |> calculate_accuracy()
  end

  # Private Functions

  defp put_predicted_at(changeset) do
    case get_field(changeset, :predicted_at) do
      nil -> put_change(changeset, :predicted_at, DateTime.utc_now() |> DateTime.truncate(:second))
      _ -> changeset
    end
  end

  defp put_verified_at(changeset) do
    case get_field(changeset, :verified_at) do
      nil -> put_change(changeset, :verified_at, DateTime.utc_now() |> DateTime.truncate(:second))
      _ -> changeset
    end
  end

  defp calculate_accuracy(changeset) do
    predicted = get_field(changeset, :predicted_outcome)
    actual = get_change(changeset, :actual_outcome)

    if predicted && actual do
      # Simple accuracy calculation - can be enhanced per prediction type
      accuracy = calculate_prediction_accuracy(predicted, actual)
      was_accurate = accuracy > 0.7

      changeset
      |> put_change(:accuracy_score, accuracy)
      |> put_change(:was_accurate, was_accurate)
    else
      changeset
    end
  end

  defp calculate_prediction_accuracy(predicted, actual) when is_map(predicted) and is_map(actual) do
    # Simple matching score - can be enhanced with domain-specific logic
    matching_keys =
      Map.keys(predicted)
      |> Enum.filter(fn key ->
        Map.get(predicted, key) == Map.get(actual, key)
      end)

    if Enum.empty?(Map.keys(predicted)) do
      0.0
    else
      length(matching_keys) / length(Map.keys(predicted))
    end
  end

  defp calculate_prediction_accuracy(predicted, actual) do
    if predicted == actual, do: 1.0, else: 0.0
  end
end
