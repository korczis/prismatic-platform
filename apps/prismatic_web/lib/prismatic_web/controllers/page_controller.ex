defmodule PrismaticWeb.PageController do
  use PrismaticWeb, :controller

  @spec home(term(), term()) :: term()
  def home(conn, _params) do
    conn
    |> put_root_layout(html: {PrismaticWeb.Layouts, :root})
    |> put_layout(html: {PrismaticWeb.Layouts, :app})
    |> assign(:current_page, :home)
    |> render(:home)
  end

  @doc """
  Root path handler for HAWKEYE mode.
  Redirects to login if not authenticated, otherwise to dashboard.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    case Map.get(conn.assigns, :current_user) do
      nil ->
        # Not logged in - redirect to login
        redirect(conn, to: "/auth/login")

      _user ->
        # Logged in - redirect to visitor intelligence dashboard
        redirect(conn, to: "/dashboard/visitors")
    end
  end

  @doc """
  Redirect /hawkeye to visitor intelligence dashboard.
  Hawkeye is now headless - this provides a friendly redirect.
  """
  @spec hawkeye_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def hawkeye_redirect(conn, _params) do
    redirect(conn, to: "/visitor-intelligence")
  end

  @doc """
  Redirect /visitors to the actual dashboard location.
  Convenience route for HAWKEYE mode.
  """
  @spec visitors_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def visitors_redirect(conn, _params) do
    case Map.get(conn.assigns, :current_user) do
      nil ->
        # Not logged in - redirect to login
        redirect(conn, to: "/auth/login")

      _user ->
        # Logged in - redirect to visitor intelligence dashboard
        redirect(conn, to: "/dashboard/visitors")
    end
  end

end
