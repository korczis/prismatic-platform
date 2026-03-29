defmodule PrismaticDd.Schemas.OutcomeRecord do
  @moduledoc """
  Ecto schema for outcome tracking in the decision engine feedback loop.

  An OutcomeRecord captures what actually happened after a decision was made,
  enabling comparison between the system's recommendation and reality.
  This is the foundation for calibration and continuous improvement.

  ## Decision Taken

  What the human decided to do:
  - `accepted` - Followed the recommendation
  - `rejected` - Went against the recommendation
  - `modified` - Partially followed with modifications
  - `deferred` - Decision postponed

  ## Actual Outcome

  What happened in reality:
  - `positive` - Good outcome (deal succeeded, no issues found)
  - `negative` - Bad outcome (deal failed, risks materialized)
  - `mixed` - Partially good, partially bad
  - `pending` - Outcome not yet known

  ## Correctness

  How well the recommendation matched reality:
  - `correct` - Recommendation aligned with outcome
  - `partially_correct` - Some aspects matched
  - `incorrect` - Recommendation was wrong
  - `indeterminate` - Cannot determine correctness
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @decisions_taken ~w(accepted rejected modified deferred)
  @actual_outcomes ~w(positive negative mixed pending)
  @correctness_values ~w(correct partially_correct incorrect indeterminate)

  schema "dd_outcome_records" do
    field :decision_taken, :string
    field :actual_outcome, :string
    field :outcome_date, :date
    field :correctness, :string
    field :hindsight_notes, :string

    # Calibration data
    field :recommended_verdict, :string
    field :recommended_confidence, :float
    field :score_at_decision, :integer
    field :confidence_delta, :float

    field :metadata, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase
    belongs_to :recommendation, PrismaticDd.Schemas.Recommendation

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_case_id decision_taken)a
  @optional_fields ~w(recommendation_id actual_outcome outcome_date correctness
    hindsight_notes recommended_verdict recommended_confidence
    score_at_decision confidence_delta metadata)a

  @doc """
  Changeset for creating an outcome record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(outcome, attrs) do
    outcome
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:decision_taken, @decisions_taken)
    |> validate_outcome()
    |> validate_correctness()
    |> foreign_key_constraint(:decision_case_id)
    |> foreign_key_constraint(:recommendation_id)
  end

  @doc """
  Changeset for recording the actual outcome (after initial decision recording).
  """
  @spec outcome_changeset(t(), map()) :: Ecto.Changeset.t()
  def outcome_changeset(outcome, attrs) do
    outcome
    |> cast(attrs, [:actual_outcome, :outcome_date, :correctness, :hindsight_notes, :confidence_delta])
    |> validate_outcome()
    |> validate_correctness()
  end

  @doc """
  Returns valid decision taken values.
  """
  @spec decisions_taken() :: [String.t()]
  def decisions_taken, do: @decisions_taken

  @doc """
  Returns valid correctness values.
  """
  @spec correctness_values() :: [String.t()]
  def correctness_values, do: @correctness_values

  defp validate_outcome(changeset) do
    case get_change(changeset, :actual_outcome) do
      nil -> changeset
      value when value in @actual_outcomes -> changeset
      _ -> add_error(changeset, :actual_outcome, "must be one of: #{Enum.join(@actual_outcomes, ", ")}")
    end
  end

  defp validate_correctness(changeset) do
    case get_change(changeset, :correctness) do
      nil -> changeset
      value when value in @correctness_values -> changeset
      _ -> add_error(changeset, :correctness, "must be one of: #{Enum.join(@correctness_values, ", ")}")
    end
  end
end
