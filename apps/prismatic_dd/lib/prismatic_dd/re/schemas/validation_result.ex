defmodule PrismaticDd.RE.Schemas.ValidationResult do
  @moduledoc """
  Ecto schema for the validation verdict on a single BP assumption.

  A `ValidationResult` records the outcome of confronting one assumption with
  the available evidence: a status, a human-readable rationale, and a
  confidence figure. Produced by the BP audit engine (Phase 8).

  ## Status

  - `verified` - Independently corroborated
  - `supported` - Backed by evidence
  - `weak` - Thin / partial support
  - `unsupported` - No supporting evidence
  - `contradicted` - Evidence conflicts with the assumption
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses [:verified, :supported, :weak, :unsupported, :contradicted]

  schema "re_validation_results" do
    field(:status, Ecto.Enum, values: @statuses)
    field(:rationale, :string)
    field(:confidence, :float)

    belongs_to(:assumption, PrismaticDd.RE.Schemas.BusinessPlanAssumption)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(assumption_id status)a
  @optional_fields ~w(rationale confidence)a

  @doc """
  Changeset for creating or updating a validation result.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(result, attrs) do
    result
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:assumption_id)
  end

  @doc """
  Returns valid statuses.
  """
  @spec statuses() :: [atom()]
  def statuses, do: @statuses
end
