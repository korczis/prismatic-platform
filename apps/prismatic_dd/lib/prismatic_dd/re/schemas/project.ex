defmodule PrismaticDd.RE.Schemas.Project do
  @moduledoc """
  Ecto schema for a residential real-estate development project.

  A `Project` is the root aggregate of the RE due-diligence domain. It owns
  locations, developments (etapy + products), business plans, competition
  zones, and absorption models. Example: "Nový Zeleneč" — a 120 ha residential
  development near Prague.

  ## Status

  - `planning` - Pre-launch, permitting and design
  - `active` - Construction / project execution in progress
  - `selling` - Units actively being sold
  - `closed` - Project completed and sold out
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses [:planning, :active, :selling, :closed]

  schema "re_projects" do
    field(:name, :string)
    field(:developer_name, :string)
    field(:total_nsa_m2, :decimal)
    field(:status, Ecto.Enum, values: @statuses, default: :planning)

    has_many(:locations, PrismaticDd.RE.Schemas.ProjectLocation, foreign_key: :project_id)
    has_many(:developments, PrismaticDd.RE.Schemas.Development, foreign_key: :project_id)
    has_many(:business_plans, PrismaticDd.RE.Schemas.BusinessPlan, foreign_key: :project_id)

    has_many(:competition_zones, PrismaticDd.RE.Schemas.CompetitionZone, foreign_key: :project_id)

    has_many(:absorption_models, PrismaticDd.RE.Schemas.AbsorptionModel, foreign_key: :project_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(name)a
  @optional_fields ~w(developer_name total_nsa_m2 status)a

  @doc """
  Changeset for creating or updating a project.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(project, attrs) do
    project
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:developer_name, max: 255)
    |> validate_number(:total_nsa_m2, greater_than_or_equal_to: 0)
  end

  @doc """
  Returns valid project statuses.
  """
  @spec statuses() :: [atom()]
  def statuses, do: @statuses
end
