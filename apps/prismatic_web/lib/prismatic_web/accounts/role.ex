defmodule PrismaticWeb.Accounts.Role do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "roles" do
    field(:name, Ecto.Enum, values: [:admin, :analyst, :viewer, :agent])
    field(:description, :string)

    has_many(:role_bindings, PrismaticWeb.Accounts.RoleBinding)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(role, attrs) do
    role
    |> cast(attrs, [:name, :description])
    |> validate_required([:name])
    |> unique_constraint(:name)
  end
end
