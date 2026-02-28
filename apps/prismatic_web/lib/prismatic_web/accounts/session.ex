defmodule PrismaticWeb.Accounts.Session do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "sessions" do
    field(:token, :string)
    field(:data, :map, default: %{})
    field(:expires_at, :naive_datetime)

    belongs_to(:user, PrismaticWeb.Accounts.User, type: :binary_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(session, attrs) do
    session
    |> cast(attrs, [:token, :data, :expires_at, :user_id])
    |> validate_required([:token, :user_id])
    |> unique_constraint(:token)
  end
end
