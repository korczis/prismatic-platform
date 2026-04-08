defmodule PrismaticDd.Core.CalibrationEvent do
  @moduledoc """
  Schema for a calibration event comparing predicted confidence vs observed success.

  Created automatically when an outcome is attached to a decision.
  Stores the delta between what the engine predicted and what actually
  happened, bucketed for aggregate correction.

  ## Calibration Model

  Simple bucket-based correction:
  - Confidence scores are bucketed into 10 bins: [0.0-0.1), [0.1-0.2), ..., [0.9-1.0]
  - Average delta per bucket is tracked over time
  - Future confidence scores are adjusted by the bucket's mean delta

  ## Fields

  - `decision_id` - Reference to the decision being calibrated
  - `predicted_confidence` - The engine's confidence at decision time
  - `observed_success` - The actual success score from the outcome
  - `calibration_delta` - observed_success - predicted_confidence
  - `absolute_error` - |calibration_delta|
  - `bucket` - Confidence bucket label, e.g. "0.7-0.8"
  - `model_version` - Engine version that produced the prediction
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "decision_core_calibration_events" do
    field :predicted_confidence, :float
    field :observed_success, :float
    field :calibration_delta, :float
    field :absolute_error, :float
    field :bucket, :string
    field :model_version, :string

    belongs_to :decision, PrismaticDd.Core.Decision

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_id predicted_confidence observed_success calibration_delta absolute_error bucket model_version)a

  @doc """
  Changeset for creating a calibration event.

  ## Examples

      iex> changeset(%CalibrationEvent{}, %{decision_id: did, predicted_confidence: 0.8, observed_success: 0.6, calibration_delta: -0.2, absolute_error: 0.2, bucket: "0.8-0.9", model_version: "1.0.0"})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = event, attrs) do
    event
    |> cast(attrs, @required_fields)
    |> validate_required(@required_fields)
    |> validate_number(:predicted_confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:observed_success, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:absolute_error, greater_than_or_equal_to: 0.0)
    |> foreign_key_constraint(:decision_id)
  end
end
