defmodule PrismaticDd.Schemas.DecisionEnvelopeRecord do
  @moduledoc """
  Persisted decision envelope for audit trail and traceability.

  A DecisionEnvelopeRecord captures the complete, sealed output of the
  decision pipeline: verdict, risk scoring, confidence, uncertainty
  decomposition, hypotheses, explanation, and pipeline telemetry.

  ## Verdicts

  - `proceed` - Safe to proceed with the deal/action
  - `proceed_with_conditions` - Proceed with specific conditions
  - `caution` - Elevated risk, additional review recommended
  - `halt` - Do not proceed, significant risks identified
  - `unknown` - Insufficient data to form a verdict

  ## Risk Levels

  - `low` - Minimal risk identified
  - `medium` - Moderate risk, manageable
  - `high` - Significant risk requiring mitigation
  - `critical` - Severe risk, likely deal-breaker
  - `unknown` - Cannot assess risk level
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @verdicts ~w(proceed proceed_with_conditions caution halt unknown)
  @risk_levels ~w(low medium high critical unknown)

  schema "dd_decision_envelopes" do
    field :trace_id, :string
    field :subject_id, :string
    field :subject_type, :string
    field :verdict, :string
    field :risk_score, :float
    field :confidence, :float
    field :risk_level, :string
    field :reasons, {:array, :map}, default: []
    field :counter_evidence, {:array, :map}, default: []
    field :evidence_refs, {:array, Ecto.UUID}, default: []
    field :uncertainty, :map, default: %{}
    field :hypotheses, {:array, :map}, default: []
    field :explanation, :map
    field :policy_version, :string
    field :pipeline_telemetry, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase, foreign_key: :case_id

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(case_id trace_id subject_id subject_type verdict
    risk_score confidence risk_level policy_version)a
  @optional_fields ~w(reasons counter_evidence evidence_refs uncertainty
    hypotheses explanation pipeline_telemetry)a

  @doc """
  Changeset for creating or updating a decision envelope record.

  ## Examples

      iex> changeset = DecisionEnvelopeRecord.changeset(%DecisionEnvelopeRecord{}, %{
      ...>   case_id: Ecto.UUID.generate(),
      ...>   trace_id: "trace-abc-123",
      ...>   subject_id: "ICO-12345678",
      ...>   subject_type: "company",
      ...>   verdict: "proceed",
      ...>   risk_score: 25.0,
      ...>   confidence: 0.85,
      ...>   risk_level: "low",
      ...>   policy_version: "v2.1.0"
      ...> })
      iex> changeset.valid?
      true

  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:verdict, @verdicts)
    |> validate_inclusion(:risk_level, @risk_levels)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> unique_constraint(:trace_id)
    |> foreign_key_constraint(:case_id)
  end

  @doc """
  Returns valid verdict values.
  """
  @spec verdicts() :: [String.t()]
  def verdicts, do: @verdicts

  @doc """
  Returns valid risk level values.
  """
  @spec risk_levels() :: [String.t()]
  def risk_levels, do: @risk_levels
end
