defmodule PrismaticDd.RE.Schemas.AbsorptionModel do
  @moduledoc """
  Ecto schema for a sales-absorption model under a given scenario.

  Captures the absorption profile (monthly / annual absorption and months of
  inventory) computed by the absorption engine (Phase 7) for a project under
  one of six market scenarios.

  ## Scenario

  One of: `bull`, `base`, `bear`, `stress`, `crisis`, `recovery`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @scenarios [:bull, :base, :bear, :stress, :crisis, :recovery]

  schema "re_absorption_models" do
    field(:scenario, Ecto.Enum, values: @scenarios)
    field(:monthly_absorption, :float)
    field(:months_of_inventory, :float)
    field(:annual_absorption, :float)

    belongs_to(:project, PrismaticDd.RE.Schemas.Project)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(project_id scenario)a
  @optional_fields ~w(monthly_absorption months_of_inventory annual_absorption)a

  @doc """
  Changeset for creating or updating an absorption model.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(model, attrs) do
    model
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:monthly_absorption, greater_than_or_equal_to: 0.0)
    |> validate_number(:months_of_inventory, greater_than_or_equal_to: 0.0)
    |> validate_number(:annual_absorption, greater_than_or_equal_to: 0.0)
    |> foreign_key_constraint(:project_id)
  end

  @doc """
  Returns valid scenarios.
  """
  @spec scenarios() :: [atom()]
  def scenarios, do: @scenarios
end
