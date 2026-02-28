defmodule PrismaticWeb.Accounts.RoleBinding do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "role_bindings" do
    belongs_to(:user, PrismaticWeb.Accounts.User, type: :binary_id)
    belongs_to(:role, PrismaticWeb.Accounts.Role, type: :binary_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(role_binding, attrs) do
    role_binding
    |> cast(attrs, [:user_id, :role_id])
    |> validate_required([:user_id, :role_id])
    |> unique_constraint([:user_id, :role_id])
  end
end
