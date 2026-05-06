# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticHawkeyeWeb.PageController do
  @moduledoc """
  Renders the Hawkeye landing page.
  """
  use PrismaticHawkeyeWeb, :controller

  @doc """
  GET / — renders the Hawkeye landing page.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    render(conn, :index)
  end
end
