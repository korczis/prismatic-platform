defmodule PrismaticDd.RE.Schemas.SourceProfile do
  @moduledoc """
  Ecto schema for the reliability profile of a data source.

  Each profile is keyed by a unique `source_id` and carries the seven quality
  dimensions used to weight evidence drawn from that source: reliability,
  freshness, coverage, independence, bias, resolution, and consistency. Used by
  the evidence graph (Phase 4) and scoring engine (Phase 8) to discount or
  amplify source contributions.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @quality_fields ~w(reliability freshness coverage independence bias resolution consistency)a

  schema "re_source_profiles" do
    field(:source_id, :string)
    field(:reliability, :float)
    field(:freshness, :float)
    field(:coverage, :float)
    field(:independence, :float)
    field(:bias, :float)
    field(:resolution, :float)
    field(:consistency, :float)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_id)a
  @optional_fields @quality_fields

  @doc """
  Changeset for creating or updating a source profile.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:source_id, min: 1, max: 255)
    |> validate_quality_ranges()
    |> unique_constraint(:source_id)
  end

  defp validate_quality_ranges(changeset) do
    Enum.reduce(@quality_fields, changeset, fn field, acc ->
      validate_number(acc, field, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    end)
  end
end
