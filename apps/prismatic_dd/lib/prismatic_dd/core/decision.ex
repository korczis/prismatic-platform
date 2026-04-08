defmodule PrismaticDd.Core.Decision do
  @moduledoc """
  Schema for the selected hypothesis — the decision output.

  Represents the deterministic selection of one hypothesis from the
  evaluated set. Includes the full reasoning trace and a deterministic
  fingerprint that allows verification of reproducibility.

  ## Selection Rule

  The decision score is computed as:

      decision_score = confidence_score - risk_penalty - uncertainty_penalty

  Where:
  - `risk_penalty = risk_score * 0.4`
  - `uncertainty_penalty = uncertainty_score * 0.3`

  Tie-breakers (in order):
  1. Lower risk_score
  2. Lower uncertainty_score
  3. Lower ordinal

  ## Deterministic Fingerprint

  SHA-256 hash of: normalized_input + engine_version + scoring_config.
  Re-running identical inputs yields the same fingerprint.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "decision_core_decisions" do
    field :decision_score, :float
    field :confidence_score, :float
    field :uncertainty_score, :float
    field :risk_score, :float
    field :selection_rationale, :string
    field :reasoning_trace, :map, default: %{}
    field :engine_version, :string
    field :deterministic_fingerprint, :string

    belongs_to :decision_input, PrismaticDd.Core.DecisionInput
    belongs_to :selected_hypothesis, PrismaticDd.Core.Hypothesis
    has_one :outcome, PrismaticDd.Core.Outcome

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_input_id selected_hypothesis_id decision_score confidence_score uncertainty_score risk_score selection_rationale engine_version deterministic_fingerprint)a
  @optional_fields ~w(reasoning_trace)a

  @doc """
  Changeset for creating a decision record.

  ## Examples

      iex> changeset(%Decision{}, %{decision_input_id: iid, selected_hypothesis_id: hid, decision_score: 0.65, confidence_score: 0.8, uncertainty_score: 0.2, risk_score: 0.3, selection_rationale: "Highest net score", engine_version: "1.0.0", deterministic_fingerprint: "abc123"})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = decision, attrs) do
    decision
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:uncertainty_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_length(:selection_rationale, min: 1)
    |> validate_length(:deterministic_fingerprint, min: 1)
    |> foreign_key_constraint(:decision_input_id)
    |> foreign_key_constraint(:selected_hypothesis_id)
    |> unique_constraint(:decision_input_id, name: :decision_core_decisions_input_unique)
  end
end
