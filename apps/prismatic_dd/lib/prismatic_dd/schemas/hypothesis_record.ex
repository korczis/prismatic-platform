defmodule PrismaticDd.Schemas.HypothesisRecord do
  @moduledoc """
  Ecto schema for persisted hypotheses in the decision engine.

  Each hypothesis is an explicit, competing explanation or assessment
  of the decision subject. Hypotheses are evaluated against evidence
  to produce posterior confidence scores.

  ## Categories

  - `risk` - Risk-related hypothesis (e.g., "target has compliance risk")
  - `opportunity` - Opportunity hypothesis (e.g., "target is investable")
  - `integrity` - Integrity hypothesis (e.g., "target exhibits opacity")
  - `operational` - Operational hypothesis (e.g., "target has fragile operations")
  - `neutral` - Neutral/informational hypothesis

  ## Lifecycle

  active -> evaluated -> selected | rejected | superseded
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @categories ~w(risk opportunity integrity operational neutral)
  @statuses ~w(active evaluated selected rejected superseded)

  schema "dd_hypotheses" do
    field :label, :string
    field :description, :string
    field :category, :string, default: "risk"
    field :prior_confidence, :float, default: 0.5
    field :posterior_confidence, :float
    field :supporting_evidence_ids, {:array, Ecto.UUID}, default: []
    field :contradicting_evidence_ids, {:array, Ecto.UUID}, default: []
    field :status, :string, default: "active"
    field :metadata, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(label decision_case_id)a
  @optional_fields ~w(description category prior_confidence posterior_confidence
    supporting_evidence_ids contradicting_evidence_ids status metadata)a

  @doc """
  Changeset for creating or updating a hypothesis.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(hypothesis, attrs) do
    hypothesis
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:category, @categories)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:prior_confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_posterior_confidence()
    |> validate_length(:label, min: 3, max: 500)
    |> foreign_key_constraint(:decision_case_id)
  end

  @doc """
  Computes evidence strength as the ratio of supporting vs total linked evidence.

  Returns 0.5 when no evidence is linked (balanced/unknown).
  """
  @spec evidence_strength(t()) :: float()
  def evidence_strength(%__MODULE__{} = h) do
    support = length(h.supporting_evidence_ids)
    contra = length(h.contradicting_evidence_ids)
    total = support + contra

    if total == 0, do: 0.5, else: support / total
  end

  @doc """
  Returns valid categories.
  """
  @spec categories() :: [String.t()]
  def categories, do: @categories

  defp validate_posterior_confidence(changeset) do
    case get_change(changeset, :posterior_confidence) do
      nil ->
        changeset

      value when is_float(value) and value >= 0.0 and value <= 1.0 ->
        changeset

      _ ->
        add_error(changeset, :posterior_confidence, "must be between 0.0 and 1.0")
    end
  end
end
