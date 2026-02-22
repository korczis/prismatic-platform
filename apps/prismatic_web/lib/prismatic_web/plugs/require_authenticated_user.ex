defmodule PrismaticWeb.Plugs.RequireAuthenticatedUser do
  @moduledoc """
  Plug to enforce authentication on protected routes.

  This plug checks if a user is authenticated (via `current_user` assign)
  and redirects to login if not authenticated.

  ## Usage

      # In router.ex
      pipeline :protected do
        plug :browser
        plug PrismaticWeb.Plugs.Auth
        plug PrismaticWeb.Plugs.RequireAuthenticatedUser
      end

  ## Options

  - `:redirect_to` - Path to redirect unauthenticated users (default: "/login")
  - `:halt_on_missing` - Whether to halt the connection (default: true)

  ## Examples

      # Default behavior (redirect to /login)
      plug PrismaticWeb.Plugs.RequireAuthenticatedUser

      # Custom redirect
      plug PrismaticWeb.Plugs.RequireAuthenticatedUser, redirect_to: "/auth/login"

  """

  import Phoenix.Controller
  import Plug.Conn

  @default_redirect_path "/login"

  def init(opts) do
    %{
      redirect_to: Keyword.get(opts, :redirect_to, @default_redirect_path),
      halt_on_missing: Keyword.get(opts, :halt_on_missing, true)
    }
  end

  @spec call(term(), term()) :: term()
  def call(conn, opts) do
    case Map.get(conn.assigns, :current_user) do
      nil ->
        handle_unauthenticated(conn, opts)

      _user ->
        conn
    end
  end

  defp handle_unauthenticated(conn, %{redirect_to: redirect_path, halt_on_missing: true}) do
    conn
    |> Phoenix.Controller.fetch_flash()
    # |> put_flash(:error, "You must be logged in to access this page.")
    |> redirect(to: redirect_path)
    |> halt()
  end

  defp handle_unauthenticated(conn, %{halt_on_missing: false}) do
    # Don't halt, but mark as unauthorized
    conn
    |> put_status(:unauthorized)
    |> assign(:unauthorized, true)
  end
end
