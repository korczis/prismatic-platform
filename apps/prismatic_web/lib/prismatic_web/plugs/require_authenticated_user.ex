defmodule PrismaticWeb.Plugs.RequireAuthenticatedUser do
  @moduledoc """
  Plug to enforce authentication on protected routes.

  This plug checks if a user is authenticated (via `current_user` assign)
  and redirects to login if not authenticated.

  ## Guest sessions (AUTH BYPASS fix)

  `PrismaticWeb.Plugs.Auth` always assigns a `current_user` — even an
  unauthenticated request gets a synthetic "guest" user (with
  `assigns[:guest?]` set to `true`) so downstream code always has a struct
  to read. Checking only `is_nil(current_user)` here therefore NEVER
  rejects anyone: a guest's `current_user` is never `nil`. This plug must
  also treat `assigns[:guest?] == true` as unauthenticated, mirroring the
  pattern already used by `PrismaticWeb.Plugs.ExDocStatic`.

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
    if unauthenticated?(conn) do
      handle_unauthenticated(conn, opts)
    else
      conn
    end
  end

  # A request counts as unauthenticated when there's no `current_user`
  # assign at all, OR when `PrismaticWeb.Plugs.Auth` populated it with its
  # synthetic guest user (`assigns[:guest?] == true`). Checking only
  # `current_user == nil` used to let every guest request through, because
  # `Auth` never leaves `current_user` as `nil` — it substitutes a guest
  # struct instead.
  @spec unauthenticated?(Plug.Conn.t()) :: boolean()
  defp unauthenticated?(conn) do
    is_nil(Map.get(conn.assigns, :current_user)) or Map.get(conn.assigns, :guest?) == true
  end

  defp handle_unauthenticated(conn, %{redirect_to: redirect_path, halt_on_missing: true}) do
    conn
    |> Phoenix.Controller.fetch_flash()
    |> put_flash(:error, "You must be logged in to access this page.")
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
