defmodule PrismaticDd.RE.Schemas.MarketObservation do
  @moduledoc """
  Ecto schema for a single market data point (price / inventory / velocity).

  Observations are geo-anchored (lat/lon) and typed by the kind of price they
  represent. They feed the price-validation engine (Phase 6) that confronts BP
  pricing assumptions with external market reality.

  ## Price kind

  - `asking` - Listed asking price
  - `achievable` - Estimated achievable / realized price
  - `transaction_estimate` - Estimate derived from transaction data
  - `forecast` - Forward-looking price projection
  - `institutional_estimate` - Estimate from an institutional report
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @price_kinds [:asking, :achievable, :transaction_estimate, :forecast, :institutional_estimate]

  schema "re_market_observations" do
    field(:source_id, :string)
    field(:price_kind, Ecto.Enum, values: @price_kinds)
    field(:price_per_m2, :decimal)
    field(:segment, :string)
    field(:inventory, :integer)
    field(:velocity, :float)
    field(:lat, :float)
    field(:lon, :float)
    field(:observed_at, :utc_datetime)
    field(:confidence, :float)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_id price_kind)a
  @optional_fields ~w(price_per_m2 segment inventory velocity lat lon observed_at confidence)a

  @doc """
  Changeset for creating or updating a market observation.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(observation, attrs) do
    observation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:price_per_m2, greater_than_or_equal_to: 0)
    |> validate_number(:inventory, greater_than_or_equal_to: 0)
    |> validate_number(:lat, greater_than_or_equal_to: -90.0, less_than_or_equal_to: 90.0)
    |> validate_number(:lon, greater_than_or_equal_to: -180.0, less_than_or_equal_to: 180.0)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Returns valid price kinds.
  """
  @spec price_kinds() :: [atom()]
  def price_kinds, do: @price_kinds
end
