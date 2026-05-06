defmodule PrismaticApi.AssetDiscovery.Asset do
  @moduledoc """
  Ecto schema for discovered assets.

  Represents an individual asset discovered during the discovery
  process, such as DNS records, TLS certificates, or HTTP headers.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @asset_types ~w(dns tls http)a

  schema "assets" do
    field(:discovery_id, :binary_id)
    field(:type, Ecto.Enum, values: @asset_types)
    field(:data, :map)
    field(:discovered_at, :utc_datetime)

    belongs_to(:discovery, PrismaticApi.AssetDiscovery.Discovery,
      foreign_key: :discovery_id,
      references: :id,
      define_field: false
    )

    timestamps()
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          discovery_id: Ecto.UUID.t() | nil,
          discovery:
            PrismaticApi.AssetDiscovery.Discovery.t() | Ecto.Association.NotLoaded.t() | nil,
          type: :dns | :tls | :http | nil,
          data: map() | nil,
          discovered_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc false
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(asset, attrs) do
    asset
    |> cast(attrs, [:discovery_id, :type, :data, :discovered_at])
    |> validate_required([:discovery_id, :type, :data, :discovered_at])
    |> validate_inclusion(:type, @asset_types)
  end
end
