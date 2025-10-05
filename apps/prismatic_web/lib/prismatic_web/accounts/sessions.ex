defmodule PrismaticWeb.Accounts.Sessions do
  @moduledoc """
  Session management for web authentication.
  """

  import Ecto.Query
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Accounts.Session

  @doc """
  Creates a new session for a user.
  """
  def create_session(user) do
    token = Ecto.UUID.generate()
    expires_at = NaiveDateTime.add(NaiveDateTime.utc_now(), 30 * 24 * 3600) # 30 days

    %Session{}
    |> Session.changeset(%{user_id: user.id, token: token, expires_at: expires_at})
    |> Repo.insert()
  end

  @doc """
  Gets user by session token.
  """
  def get_user_by_session(token) do
    now = NaiveDateTime.utc_now()

    from(s in Session,
      join: u in assoc(s, :user),
      where: s.token == ^token and s.expires_at > ^now,
      select: u
    )
    |> Repo.one()
  end

  @doc """
  Expires a session.
  """
  def expire_session(token) do
    from(s in Session, where: s.token == ^token)
    |> Repo.update_all(set: [expires_at: NaiveDateTime.utc_now()])
  end
end
