defmodule PrismaticWeb.Accounts.ApiTokens do
  @moduledoc """
  API token management.
  """

  import Ecto.Query

  alias PrismaticWeb.Accounts.ApiToken
  alias PrismaticWeb.Repo

  @doc """
  Generates a new API token for a user.
  """
  @spec generate_token(term(), term(), term()) :: term()
  def generate_token(user, name, type \\ :personal, scopes \\ [], expires_in_days \\ 365) do
    token = "prism_" <> Base.encode64(:crypto.strong_rand_bytes(32), padding: false)
    hashed = :sha256 |> :crypto.hash(token) |> Base.encode16(case: :lower)
    expires_at = NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.add(expires_in_days * 24 * 3600)

    %ApiToken{}
    |> ApiToken.changeset(%{
      user_id: user.id,
      token_hash: hashed,
      name: name,
      type: type,
      scopes: scopes,
      expires_at: expires_at
    })
    |> Repo.insert()
    |> case do
      {:ok, _} -> {:ok, token}
      error -> error
    end
  end

  @doc """
  Verifies a token and returns the user if valid.
  """
  @spec verify_token(term()) :: term()
  def verify_token(token) do
    case String.split(token, "_", parts: 2) do
      ["prism", raw] ->
        hashed = :sha256 |> :crypto.hash("prism_" <> raw) |> Base.encode16(case: :lower)
        now = DateTime.truncate(NaiveDateTime.utc_now(), :second)

        Repo.one(
          from(t in ApiToken,
            join: u in assoc(t, :user),
            where: t.token_hash == ^hashed and is_nil(t.revoked_at) and t.expires_at > ^now,
            select: {u, t.scopes}
          )
        )

      _ ->
        nil
    end
  end
end
