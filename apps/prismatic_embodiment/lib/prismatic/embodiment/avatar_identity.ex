defmodule PrismaticEmbodiment.AvatarIdentity do
  @moduledoc """
  Ecto schema for cross-session avatar identity entity.

  Represents a persistent avatar with an associated current persona signature.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          handle: String.t(),
          current_persona_signature_id: integer() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "avatar_identities" do
    field(:handle, :string)
    field(:current_persona_signature_id, :integer)
    timestamps(type: :utc_datetime_usec)
  end

  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(avatar, attrs) do
    avatar
    |> cast(attrs, [:handle, :current_persona_signature_id])
    |> validate_required([:handle])
    |> validate_length(:handle, min: 1, max: 64)
    |> validate_format(:handle, ~r/^[a-z0-9]+(-[a-z0-9]+)*$/, message: "must be lowercase alphanumeric with hyphens")
    |> unique_constraint(:handle)
  end
end
