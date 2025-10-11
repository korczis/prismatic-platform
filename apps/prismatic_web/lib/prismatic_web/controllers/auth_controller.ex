defmodule PrismaticWeb.AuthController do
  @moduledoc """
  Authentication controller for logout functionality.

  Uses controller instead of LiveView for immediate session deletion.
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Accounts

  @doc """
  Logs out the user by deleting the session token.
  """
  def logout(conn, _params) do
    token = get_session(conn, :user_token)

    if token do
      Accounts.delete_user_session_token(token)
    end

    conn
    |> put_flash(:info, "Logged out successfully.")
    |> clear_session()
    |> redirect(to: "/login")
  end
end
