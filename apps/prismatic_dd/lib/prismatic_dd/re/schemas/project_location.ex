defmodule PrismaticDd.RE.Schemas.ProjectLocation do
  @moduledoc """
  Ecto schema for the geographic location(s) of an RE project.

  A project may have one or more locations (multiple parcels / cadastral
  units). Stores WGS-84 coordinates plus Czech cadastral metadata used to
  anchor market observations and competition zones.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  schema "re_project_locations" do
    field(:lat, :float)
    field(:lon, :float)
    field(:address, :string)
    field(:cadastral_unit, :string)
    field(:district, :string)

    belongs_to(:project, PrismaticDd.RE.Schemas.Project)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(project_id)a
  @optional_fields ~w(lat lon address cadastral_unit district)a

  @doc """
  Changeset for creating or updating a project location.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(location, attrs) do
    location
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:lat, greater_than_or_equal_to: -90.0, less_than_or_equal_to: 90.0)
    |> validate_number(:lon, greater_than_or_equal_to: -180.0, less_than_or_equal_to: 180.0)
    |> validate_length(:cadastral_unit, max: 255)
    |> foreign_key_constraint(:project_id)
  end
end
