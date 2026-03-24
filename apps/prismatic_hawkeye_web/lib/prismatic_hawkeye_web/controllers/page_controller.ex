# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticHawkeyeWeb.PageController do
  @moduledoc """
  Renders the Hawkeye landing page.
  """
  use PrismaticHawkeyeWeb, :controller

  def index(conn, _params) do
    render(conn, :index)
  end
end
