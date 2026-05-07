defmodule PrismaticHawkeyeWeb.Auth do
  @moduledoc """
  Authentication plugs for Hawkeye web interface.

  Provides plugs for fetching and requiring authenticated users
  for the Hawkeye visitor intelligence system.
  """

  import Phoenix.Controller
  import Plug.Conn

  alias PrismaticHawkeye.Accounts

  # Make this module work as a plug by implementing init/1 and call/2
  def init(action) when is_atom(action), do: action

  def call(conn, action) when is_atom(action) do
    apply(__MODULE__, action, [conn, []])
  end

  @doc """
  Fetches the current Hawkeye user from the session.

  Reads the :hawkeye_user_id from the session and loads the corresponding user.
  Assigns the user to :current_user in the conn's assigns, or nil if not found.
  """
  def fetch_current_hawkeye_user(conn, _opts) do
    # Ensure session is fetched
    conn =
      if Map.has_key?(conn.private, :plug_session_fetch) do
        conn
      else
        fetch_session(conn, [])
      end

    user_id = get_session(conn, :hawkeye_user_id)

    user =
      if user_id do
        try do
          Accounts.get_user!(user_id)
        rescue
          Ecto.NoResultsError -> nil
          Ecto.Query.CastError -> nil
        end
      end

    assign(conn, :current_user, user)
  end

  @doc """
  Requires an authenticated Hawkeye user.

  If no current_user is assigned, redirects to the login page with an error message.
  Otherwise, allows the request to continue.
  """
  def require_hawkeye_user(conn, _opts) do
    if Map.get(conn.assigns, :current_user) do
      conn
    else
      conn
      |> put_flash(:error, "You must be logged in to access this page.")
      |> redirect(to: "/login")
      |> halt()
    end
  end

  @doc """
  Redirects if user is already authenticated.

  Useful for login/register pages that shouldn't be accessible to logged-in users.
  """
  def redirect_if_hawkeye_authenticated(conn, _opts) do
    if Map.get(conn.assigns, :current_user) do
      conn
      |> redirect(to: "/dashboard")
      |> halt()
    else
      conn
    end
  end

  @doc """
  Logs out the current Hawkeye user.

  Clears the session and removes the current_user from assigns.
  """
  def log_out_hawkeye_user(conn) do
    conn
    |> clear_session()
    |> assign(:current_user, nil)
  end

  @doc """
  Logs in a Hawkeye user.

  Stores the user's ID in the session and assigns the user to current_user.
  """
  def log_in_hawkeye_user(conn, user) do
    conn
    |> put_session(:hawkeye_user_id, user.id)
    |> assign(:current_user, user)
  end
end
