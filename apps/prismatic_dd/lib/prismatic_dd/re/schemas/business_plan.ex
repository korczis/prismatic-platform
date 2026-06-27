defmodule PrismaticDd.RE.Schemas.BusinessPlan do
  @moduledoc """
  Ecto schema for a project's business plan (BP).

  A `BusinessPlan` is the container for the financial model of a project. It
  references the source document (the authoritative xlsx) and owns one or
  more versions, each carrying a scenario (base/bear/bull) and a reconciled
  GDV anchor.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  schema "re_business_plans" do
    field(:source_doc_ref, :string)

    belongs_to(:project, PrismaticDd.RE.Schemas.Project)

    has_many(:versions, PrismaticDd.RE.Schemas.BusinessPlanVersion, foreign_key: :business_plan_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(project_id)a
  @optional_fields ~w(source_doc_ref)a

  @doc """
  Changeset for creating or updating a business plan.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(business_plan, attrs) do
    business_plan
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:source_doc_ref, max: 1024)
    |> foreign_key_constraint(:project_id)
  end
end
