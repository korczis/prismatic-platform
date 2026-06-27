defmodule PrismaticDd.RE.Schemas.InstitutionalReport do
  @moduledoc """
  Ecto schema for a metric extracted from an institutional market report.

  Captures a single published metric (with unit and coverage) from a named
  institutional publisher. These act as high-reliability external anchors for
  validating BP market and demand assumptions.

  ## Publisher

  One of: `cbre`, `savills`, `knight_frank`, `jll`, `colliers`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @publishers [:cbre, :savills, :knight_frank, :jll, :colliers]

  schema "re_institutional_reports" do
    field(:publisher, Ecto.Enum, values: @publishers)
    field(:metric, :string)
    field(:value, :decimal)
    field(:unit, :string)
    field(:published_on, :date)
    field(:coverage, :string)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(publisher metric)a
  @optional_fields ~w(value unit published_on coverage)a

  @doc """
  Changeset for creating or updating an institutional report metric.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(report, attrs) do
    report
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:metric, min: 1, max: 500)
    |> validate_length(:coverage, max: 500)
  end

  @doc """
  Returns valid publishers.
  """
  @spec publishers() :: [atom()]
  def publishers, do: @publishers
end
