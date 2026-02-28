defmodule PrismaticHawkeyeWeb.PageController do
  use PrismaticHawkeyeWeb, :controller

  def index(conn, _params) do
    render(conn, :index)
  end
end
