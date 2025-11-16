defmodule PrismaticWeb.Plugs.Auth do
  @moduledoc """
  Plug for web authentication via sessions.
  """

  import Plug.Conn

  alias PrismaticWeb.Accounts.Sessions

  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    case get_session(conn, :user_token) do
      nil ->
        assign(conn, :current_user, nil)

      token ->
        case Sessions.get_user_by_session(token) do
          nil ->
            conn
            |> delete_session(:user_token)
            |> assign(:current_user, nil)

          user ->
            user = PrismaticWeb.Repo.preload(user, role_bindings: :role)
            assign(conn, :current_user, user)
        end
    end
  end
end
