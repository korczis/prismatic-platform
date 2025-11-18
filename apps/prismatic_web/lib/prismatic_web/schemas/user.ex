defmodule PrismaticWeb.Schemas.User do
  @moduledoc """
  User schema for authentication and authorization.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type role :: :user | :admin | :super_admin

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          email: String.t() | nil,
          name: String.t() | nil,
          role: role(),
          is_active: boolean(),
          last_login_at: DateTime.t() | nil,
          preferences: map(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field(:email, :string)
    field(:name, :string)
    field(:role, Ecto.Enum, values: [:user, :admin, :super_admin], default: :user)
    field(:is_active, :boolean, default: true)
    field(:last_login_at, :utc_datetime)
    field(:preferences, :map, default: %{})

    timestamps()
  end

  @doc false
<<<<<<< HEAD
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
=======
  @spec changeset(term(), term()) :: term()
>>>>>>> gh/claude/add-typespec-every-017U7fUbbPXA4LRT2pqKEDnP
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :name, :role, :is_active, :last_login_at, :preferences])
    |> validate_required([:email, :name])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "must be a valid email")
    |> validate_length(:name, min: 1, max: 255)
    |> unique_constraint(:email)
  end
end
