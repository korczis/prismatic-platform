defmodule PrismaticDd.RE.Schemas.BusinessPlanVersion do
  @moduledoc """
  Ecto schema for a specific version of a business plan under one scenario.

  Each version pins a scenario (`base`/`bear`/`bull`), the ingestion time,
  and the GDV anchor in CZK — the BP's own authoritative total that all
  reconstructed totals must reconcile against (Anchor & Reconcile protocol).

  ## Scenario

  - `base` - Central case
  - `bear` - Conservative / downside case
  - `bull` - Optimistic / upside case
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @scenarios [:base, :bear, :bull]

  schema "re_business_plan_versions" do
    field(:version, :string)
    field(:scenario, Ecto.Enum, values: @scenarios)
    field(:ingested_at, :utc_datetime)
    field(:gdv_anchor_czk, :decimal)

    belongs_to(:business_plan, PrismaticDd.RE.Schemas.BusinessPlan)

    has_many(:assumptions, PrismaticDd.RE.Schemas.BusinessPlanAssumption, foreign_key: :business_plan_version_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(business_plan_id scenario)a
  @optional_fields ~w(version ingested_at gdv_anchor_czk)a

  @doc """
  Changeset for creating or updating a business plan version.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(version, attrs) do
    version
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:version, max: 100)
    |> validate_number(:gdv_anchor_czk, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:business_plan_id)
  end

  @doc """
  Returns valid scenarios.
  """
  @spec scenarios() :: [atom()]
  def scenarios, do: @scenarios
end
