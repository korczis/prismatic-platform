defmodule PrismaticWeb.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "users" do
    field :email, :string
    field :hashed_password, :string
    field :confirmed_at, :naive_datetime

    has_many :api_tokens, PrismaticWeb.Accounts.ApiToken
    has_many :role_bindings, PrismaticWeb.Accounts.RoleBinding
    has_many :audit_events, PrismaticWeb.Accounts.AuditEvent, foreign_key: :actor_id

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :hashed_password, :confirmed_at])
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
    |> unique_constraint(:email)
  end
end
