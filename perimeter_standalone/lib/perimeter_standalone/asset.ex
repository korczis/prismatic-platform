defmodule PerimeterStandalone.Asset do
  @moduledoc """
  Ecto schema for discovered assets.

  Stores individual asset data discovered during network analysis.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "perimeter_assets" do
    field :type, :string
    field :data, :map, default: %{}
    field :confidence, :float, default: 1.0
    field :discovered_at, :utc_datetime_usec

    belongs_to :discovery, PerimeterStandalone.Discovery,
      foreign_key: :discovery_id,
      references: :id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating an asset record.
  """
  def changeset(asset, attrs) do
    asset
    |> cast(attrs, [
      :discovery_id,
      :type,
      :data,
      :confidence,
      :discovered_at
    ])
    |> validate_required([:discovery_id, :type])
    |> validate_inclusion(:type, ["dns", "tls", "http", "subdomain"])
    |> validate_number(:confidence, greater_than: 0, less_than_or_equal_to: 1)
    |> foreign_key_constraint(:discovery_id)
  end
end