defmodule PrismaticWeb.Plugs.Auth do
  @moduledoc """
  Plug for web authentication via sessions.
  """

  import Plug.Conn

  alias PrismaticWeb.Accounts

  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    case get_session(conn, :user_token) do
      nil ->
        # Assign guest user when no authentication present
        guest_user = get_guest_user()

        conn
        |> assign(:current_user, guest_user)
        |> assign(:guest?, true)

      token ->
        case Accounts.get_user_by_session_token(token) do
          nil ->
            # Invalid token - assign guest user
            guest_user = get_guest_user()

            conn
            |> delete_session(:user_token)
            |> assign(:current_user, guest_user)
            |> assign(:guest?, true)

          user ->
            conn
            |> assign(:current_user, user)
            |> assign(:guest?, false)
        end
    end
  end

  # Private function to get the guest user
  defp get_guest_user do
    case Accounts.get_user_by_email("guest@prismatic.local") do
      nil -> fallback_guest_user()
      guest_user -> guest_user
    end
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      require Logger

      Logger.warning("[Auth] Guest user lookup failed (#{Exception.message(e)}), using fallback")

      fallback_guest_user()
  end

  defp fallback_guest_user do
    %PrismaticWeb.Accounts.User{
      id: "00000000-0000-0000-0000-000000000001",
      email: "guest@prismatic.local",
      hashed_password: nil,
      confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)
    }
  end
end
