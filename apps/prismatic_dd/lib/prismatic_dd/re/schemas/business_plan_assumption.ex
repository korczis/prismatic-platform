defmodule PrismaticDd.RE.Schemas.BusinessPlanAssumption do
  @moduledoc """
  Ecto schema for a single, auditable assumption inside a BP version.

  Each assumption is a leaf input of the financial model (e.g. an apartment
  price per m², a price-growth rate, an absorption velocity). It carries the
  source cell reference, the validated status, and a vector of scoring
  dimensions populated by the BP audit engine (Phase 8).

  ## Category

  One of: `pricing`, `velocity`, `absorption`, `timing`, `financing`,
  `construction`, `market`, `demand`, `capital`.

  ## Status (default `unsupported` — fail-closed)

  - `verified` - Independently corroborated
  - `supported` - Backed by evidence, not fully verified
  - `weak` - Thin / partial support
  - `unsupported` - No supporting evidence (default)
  - `contradicted` - Evidence conflicts with the assumption
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @categories [
    :pricing,
    :velocity,
    :absorption,
    :timing,
    :financing,
    :construction,
    :market,
    :demand,
    :capital
  ]
  @scenarios [:base, :bear, :bull]
  @statuses [:verified, :supported, :weak, :unsupported, :contradicted]

  @score_fields ~w(evidence_score contradiction_score confidence_score risk_score uncertainty_score approval_impact_score)a

  schema "re_business_plan_assumptions" do
    field(:category, Ecto.Enum, values: @categories)
    field(:label, :string)
    field(:value, :decimal)
    field(:unit, :string)
    field(:scenario, Ecto.Enum, values: @scenarios)
    field(:source_cell, :string)
    field(:status, Ecto.Enum, values: @statuses, default: :unsupported)
    field(:evidence_score, :float)
    field(:contradiction_score, :float)
    field(:confidence_score, :float)
    field(:risk_score, :float)
    field(:uncertainty_score, :float)
    field(:approval_impact_score, :float)

    belongs_to(:business_plan_version, PrismaticDd.RE.Schemas.BusinessPlanVersion)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(business_plan_version_id category label scenario)a
  @optional_fields [:value, :unit, :source_cell, :status] ++ @score_fields

  @doc """
  Changeset for creating or updating a BP assumption.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(assumption, attrs) do
    assumption
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:label, min: 1, max: 500)
    |> validate_score_ranges()
    |> foreign_key_constraint(:business_plan_version_id)
  end

  @doc """
  Returns valid assumption categories.
  """
  @spec categories() :: [atom()]
  def categories, do: @categories

  @doc """
  Returns valid assumption statuses.
  """
  @spec statuses() :: [atom()]
  def statuses, do: @statuses

  defp validate_score_ranges(changeset) do
    Enum.reduce(@score_fields, changeset, fn field, acc ->
      validate_number(acc, field, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    end)
  end
end
