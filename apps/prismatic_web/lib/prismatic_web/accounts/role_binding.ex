defmodule PrismaticWeb.Accounts.RoleBinding do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  schema "role_bindings" do
    belongs_to(:user, PrismaticWeb.Accounts.User)
    belongs_to(:role, PrismaticWeb.Accounts.Role)

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(role_binding, attrs) do
    role_binding
    |> cast(attrs, [:user_id, :role_id])
    |> validate_required([:user_id, :role_id])
    |> unique_constraint([:user_id, :role_id])
  end
end
