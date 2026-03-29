defmodule PrismaticDd.Schemas.Recommendation do
  @moduledoc """
  Ecto schema for decision recommendations.

  A Recommendation is the primary decision output of the engine.
  It carries a clear verdict, confidence score, and comprehensive
  explanation including drivers, counter-evidence, and what would
  change the recommendation.

  ## Verdicts

  - `proceed` - Safe to proceed with the decision
  - `proceed_with_conditions` - Proceed but with specific mitigations
  - `caution` - Elevated risk, additional investigation recommended
  - `halt` - Do not proceed, unacceptable risk level

  ## Risk Levels

  - `low` - Minimal risk identified
  - `medium` - Moderate risk, manageable
  - `high` - Significant risk requiring attention
  - `critical` - Severe risk, likely deal-breaker
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @verdicts ~w(proceed proceed_with_conditions caution halt)
  @risk_levels ~w(low medium high critical)

  schema "dd_recommendations" do
    field :verdict, :string
    field :confidence, :float
    field :risk_level, :string, default: "medium"

    # Explanation
    field :summary, :string
    field :top_drivers, {:array, :map}, default: []
    field :counter_evidence, {:array, :map}, default: []
    field :what_would_change, {:array, :string}, default: []
    field :missing_critical, {:array, :string}, default: []

    # Hypothesis selection
    field :selected_hypothesis_id, Ecto.UUID
    field :hypothesis_ranking, {:array, :map}, default: []

    field :metadata, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase
    belongs_to :score_card, PrismaticDd.Schemas.ScoreCard

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_case_id verdict confidence summary)a
  @optional_fields ~w(score_card_id risk_level top_drivers counter_evidence
    what_would_change missing_critical selected_hypothesis_id
    hypothesis_ranking metadata)a

  @doc """
  Changeset for creating a recommendation.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(recommendation, attrs) do
    recommendation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:verdict, @verdicts)
    |> validate_inclusion(:risk_level, @risk_levels)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_length(:summary, min: 10, max: 5000)
    |> foreign_key_constraint(:decision_case_id)
    |> foreign_key_constraint(:score_card_id)
  end

  @doc """
  Returns valid verdicts.
  """
  @spec verdicts() :: [String.t()]
  def verdicts, do: @verdicts

  @doc """
  Returns a human-readable label for a verdict.
  """
  @spec verdict_label(String.t()) :: String.t()
  def verdict_label("proceed"), do: "Proceed"
  def verdict_label("proceed_with_conditions"), do: "Proceed with Conditions"
  def verdict_label("caution"), do: "Caution"
  def verdict_label("halt"), do: "Halt"
  def verdict_label(other), do: String.capitalize(to_string(other))
end
