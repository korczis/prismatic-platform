defmodule PrismaticWeb.Schemas.User do
  @moduledoc """
  User schema for authentication and authorization.
  """

  use Ecto.Schema

  import Ecto.Changeset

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
  @spec changeset(term(), term()) :: term()
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :name, :role, :is_active, :last_login_at, :preferences])
    |> validate_required([:email, :name])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "must be a valid email")
    |> validate_length(:name, min: 1, max: 255)
    |> unique_constraint(:email)
  end
end
