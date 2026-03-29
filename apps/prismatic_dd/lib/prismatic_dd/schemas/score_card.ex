defmodule PrismaticDd.Schemas.ScoreCard do
  @moduledoc """
  Ecto schema for multi-dimension scorecards in the decision engine.

  A ScoreCard captures a versioned, deterministic assessment across
  four risk dimensions with configurable weights. Each version is
  immutable once created; new assessments create new versions.

  ## Dimensions (0-100 each)

  1. **Legal/Compliance** (default weight: 0.30)
     - Regulatory compliance, legal exposure, litigation risk
  2. **Financial/Operational** (default weight: 0.25)
     - Financial health, operational stability, business continuity
  3. **Integrity/Transparency** (default weight: 0.25)
     - Corporate governance, disclosure quality, beneficial ownership clarity
  4. **Evidence Completeness** (default weight: 0.20)
     - Coverage of critical evidence areas, data quality, source diversity

  ## Computed Fields

  - `overall_score` - Weighted average of dimension scores (0-100)
  - `confidence` - Epistemic confidence in the assessment (0.0-1.0)
  - `contradiction_index` - Ratio of contradictory evidence (0.0-1.0)
  - `evidence_coverage` - Ratio of covered evidence categories (0.0-1.0)
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  schema "dd_score_cards" do
    field :version, :integer, default: 1
    field :engine_version, :string
    field :scoring_hash, :string

    # Dimension scores (0-100)
    field :legal_compliance_score, :integer, default: 0
    field :financial_operational_score, :integer, default: 0
    field :integrity_transparency_score, :integer, default: 0
    field :evidence_completeness_score, :integer, default: 0

    # Weights (sum to 1.0)
    field :legal_weight, :float, default: 0.3
    field :financial_weight, :float, default: 0.25
    field :integrity_weight, :float, default: 0.25
    field :evidence_weight, :float, default: 0.2

    # Computed aggregates
    field :overall_score, :integer, default: 0
    field :confidence, :float, default: 0.0
    field :contradiction_index, :float, default: 0.0
    field :evidence_coverage, :float, default: 0.0

    # Breakdown details
    field :dimension_details, :map, default: %{}
    field :top_drivers, {:array, :map}, default: []
    field :missing_evidence, {:array, :string}, default: []
    field :contradictions, {:array, :map}, default: []

    field :metadata, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_case_id engine_version)a
  @score_fields ~w(legal_compliance_score financial_operational_score
    integrity_transparency_score evidence_completeness_score)a
  @weight_fields ~w(legal_weight financial_weight integrity_weight evidence_weight)a
  @computed_fields ~w(overall_score confidence contradiction_index evidence_coverage)a
  @detail_fields ~w(version scoring_hash dimension_details top_drivers
    missing_evidence contradictions metadata)a

  @doc """
  Changeset for creating a scorecard.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(scorecard, attrs) do
    all_optional = @score_fields ++ @weight_fields ++ @computed_fields ++ @detail_fields

    scorecard
    |> cast(attrs, @required_fields ++ all_optional)
    |> validate_required(@required_fields)
    |> validate_score_range(:legal_compliance_score)
    |> validate_score_range(:financial_operational_score)
    |> validate_score_range(:integrity_transparency_score)
    |> validate_score_range(:evidence_completeness_score)
    |> validate_score_range(:overall_score)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:contradiction_index, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:evidence_coverage, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_weights_sum()
    |> foreign_key_constraint(:decision_case_id)
    |> unique_constraint([:decision_case_id, :version])
  end

  defp validate_score_range(changeset, field) do
    validate_number(changeset, field,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
  end

  defp validate_weights_sum(changeset) do
    lw = get_field(changeset, :legal_weight) || 0.3
    fw = get_field(changeset, :financial_weight) || 0.25
    iw = get_field(changeset, :integrity_weight) || 0.25
    ew = get_field(changeset, :evidence_weight) || 0.2

    total = Float.round(lw + fw + iw + ew, 2)

    if total < 0.99 or total > 1.01 do
      add_error(changeset, :legal_weight, "dimension weights must sum to 1.0 (got #{total})")
    else
      changeset
    end
  end
end
