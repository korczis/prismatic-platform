defmodule PrismaticApi.AssetDiscovery.Discovery do
  @moduledoc """
  Ecto schema for asset discovery records.

  Represents a single discovery operation for a domain, tracking
  its status, timing, and any errors.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(pending running completed failed)a

  schema "discoveries" do
    field(:discovery_id, :string)
    field(:domain, :string)
    field(:status, Ecto.Enum, values: @statuses)
    field(:error_message, :string)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)

    has_many(:assets, PrismaticApi.AssetDiscovery.Asset, foreign_key: :discovery_id)

    timestamps()
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          discovery_id: String.t() | nil,
          domain: String.t() | nil,
          status: :pending | :running | :completed | :failed | nil,
          error_message: String.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          assets: [PrismaticApi.AssetDiscovery.Asset.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc false
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(discovery, attrs) do
    discovery
    |> cast(attrs, [:discovery_id, :domain, :status, :error_message, :started_at, :completed_at])
    |> validate_required([:discovery_id, :domain, :status])
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint(:discovery_id)
  end

  @doc """
  Generates a unique discovery ID.
  """
  @spec generate_discovery_id() :: String.t()
  def generate_discovery_id do
    "disc_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end
end
