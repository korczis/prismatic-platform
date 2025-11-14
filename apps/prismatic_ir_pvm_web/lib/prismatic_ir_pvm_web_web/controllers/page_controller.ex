defmodule PrismaticIrPvmWebWeb.PageController do
  use PrismaticIrPvmWebWeb, :controller

  def home(conn, _params) do
    render(conn, :home, layout: false)
  end
end
