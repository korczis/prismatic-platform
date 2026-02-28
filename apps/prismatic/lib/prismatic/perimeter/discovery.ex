defmodule Prismatic.Perimeter.Discovery do
  @moduledoc """
  Ecto schema for asset discovery records.

  Represents a single discovery operation for a domain, tracking
  its status, timing, and any errors.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(pending running completed failed)

  schema "perimeter_discoveries" do
    field(:discovery_id, :string)
    field(:domain, :string)
    field(:status, :string)
    field(:error_message, :string)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)

    # Relationships
    has_many(:assets, Prismatic.Perimeter.Asset,
      foreign_key: :discovery_id,
      references: :id
    )

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:discovery_id, :domain, :status]
  @optional_fields [:error_message, :started_at, :completed_at]

  @doc """
  Changeset for creating/updating a discovery record.
  """
  def changeset(discovery, attrs) do
    discovery
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:domain, min: 3, max: 255)
    |> unique_constraint(:discovery_id)
  end

  @doc """
  Generates a unique discovery ID.
  """
  def generate_discovery_id do
    "disc_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end
end
