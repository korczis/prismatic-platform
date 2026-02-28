defmodule PrismaticWeb.Accounts.Sessions do
  @moduledoc """
  Session management for web authentication.
  """

  import Ecto.Query

  alias PrismaticWeb.Accounts.Session
  alias PrismaticWeb.Repo

  @doc """
  Creates a new session for a user.
  """
  @spec create_session(term()) :: {:ok, term()} | {:error, term()}
  def create_session(user) do
    token = Ecto.UUID.generate()
    # 30 days
    expires_at = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second) |> NaiveDateTime.add(30 * 24 * 3600)

    %Session{}
    |> Session.changeset(%{user_id: user.id, token: token, expires_at: expires_at})
    |> Repo.insert()
  end

  @doc """
  Gets user by session token.
  """
  @spec get_user_by_session(term()) :: {:ok, term()} | {:error, term()}
  def get_user_by_session(token) do
    now = NaiveDateTime.truncate(NaiveDateTime.utc_now(), :second)

    Repo.one(
      from(s in Session, join: u in assoc(s, :user), where: s.token == ^token and s.expires_at > ^now, select: u)
    )
  end

  @doc """
  Expires a session.
  """
  @spec expire_session(term()) :: term()
  def expire_session(token) do
    Repo.update_all(from(s in Session, where: s.token == ^token),
      set: [expires_at: NaiveDateTime.truncate(NaiveDateTime.utc_now(), :second)]
    )
  end
end
