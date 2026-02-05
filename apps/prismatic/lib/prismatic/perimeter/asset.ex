defmodule Prismatic.Perimeter.Asset do
  @moduledoc """
  Ecto schema for discovered assets.

  Represents an individual asset discovered during the discovery
  process, such as DNS records, TLS certificates, or HTTP headers.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "perimeter_assets" do
    field(:type, :string)
    field(:data, :map)
    field(:confidence, :float)
    field(:discovered_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:discovery, Prismatic.Perimeter.Discovery)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:type, :discovery_id]
  @optional_fields [:data, :confidence, :discovered_at]

  @doc """
  Changeset for creating/updating an asset record.
  """
  def changeset(asset, attrs) do
    asset
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, [
      "dns",
      "tls",
      "http",
      "subdomain",
      "certificate",
      "port",
      "service"
    ])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:discovery_id)
  end
end
