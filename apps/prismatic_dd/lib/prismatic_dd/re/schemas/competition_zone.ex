defmodule PrismaticDd.RE.Schemas.CompetitionZone do
  @moduledoc """
  Ecto schema for a competition catchment zone around a project.

  A zone is defined by a radius and carries the computed competition indices
  produced by the competition engine (Phase 5). These indices quantify how
  crowded, saturated, and pressured the local market is around the project.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  schema "re_competition_zones" do
    field(:radius_m, :integer)
    field(:competition_density_index, :float)
    field(:supply_saturation_index, :float)
    field(:developer_concentration_index, :float)
    field(:future_supply_risk_index, :float)
    field(:market_pressure_index, :float)

    belongs_to(:project, PrismaticDd.RE.Schemas.Project)

    timestamps(type: :utc_datetime_usec)
  end

  @index_fields ~w(competition_density_index supply_saturation_index developer_concentration_index future_supply_risk_index market_pressure_index)a

  @required_fields ~w(project_id)a
  @optional_fields [:radius_m] ++ @index_fields

  @doc """
  Changeset for creating or updating a competition zone.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(zone, attrs) do
    zone
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:radius_m, greater_than_or_equal_to: 0)
    |> validate_index_ranges()
    |> foreign_key_constraint(:project_id)
  end

  defp validate_index_ranges(changeset) do
    Enum.reduce(@index_fields, changeset, fn field, acc ->
      validate_number(acc, field, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    end)
  end
end
