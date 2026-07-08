defmodule PrismaticDd.RE.Schemas.Development do
  @moduledoc """
  Ecto schema for a development unit (etapa + product) within a project.

  Each row captures the saleable net area (NSA) for one product type within
  one construction phase (etapa). A project's total NSA is the sum of its
  developments across etapy and products.

  ## Product

  - `apartment` - Apartment unit
  - `house` - Detached family house
  - `row_house` - Row / terraced house
  - `cellar` - Cellar storage unit
  - `parking` - Parking space
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @products [:apartment, :house, :row_house, :cellar, :parking]

  schema "re_developments" do
    field(:etapa, :integer)
    field(:product, Ecto.Enum, values: @products)
    field(:nsa_m2, :decimal)

    belongs_to(:project, PrismaticDd.RE.Schemas.Project)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(project_id product)a
  @optional_fields ~w(etapa nsa_m2)a

  @doc """
  Changeset for creating or updating a development.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(development, attrs) do
    development
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:etapa, greater_than_or_equal_to: 0)
    |> validate_number(:nsa_m2, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:project_id)
  end

  @doc """
  Returns valid product types.
  """
  @spec products() :: [atom()]
  def products, do: @products
end
