defmodule PrismaticWeb.Accounts.ApiToken do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  schema "api_tokens" do
    field(:token_hash, :string)
    field(:name, :string)
    field(:type, Ecto.Enum, values: [:personal, :service])
    field(:scopes, {:array, :string}, default: [])
    field(:expires_at, :naive_datetime)
    field(:revoked_at, :naive_datetime)

    belongs_to(:user, PrismaticWeb.Accounts.User)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(api_token, attrs) do
    api_token
    |> cast(attrs, [:token_hash, :name, :type, :scopes, :expires_at, :revoked_at, :user_id])
    |> validate_required([:token_hash, :user_id])
    |> unique_constraint(:token_hash)
  end
end
