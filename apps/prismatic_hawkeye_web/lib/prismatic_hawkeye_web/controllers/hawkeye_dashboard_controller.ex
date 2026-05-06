defmodule PrismaticHawkeyeWeb.HawkeyeDashboardController do
  @moduledoc """
  Dashboard controller for authenticated Hawkeye users.

  Provides the main interface for Hawkeye Visitor Intelligence features.
  Requires authentication via HawkeyeAuthController plugs.
  """

  use PrismaticHawkeyeWeb, :controller

  @doc """
  GET /dashboard — renders the main Hawkeye dashboard for the
  authenticated user.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    # Current user is available via conn.assigns.current_hawkeye_user
    # set by the authentication pipeline
    user = conn.assigns.current_hawkeye_user
    render(conn, :index, user: user)
  end
end
