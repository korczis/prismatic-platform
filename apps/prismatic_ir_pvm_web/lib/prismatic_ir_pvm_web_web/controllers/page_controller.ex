defmodule PrismaticIrPvmWebWeb.PageController do
  use PrismaticIrPvmWebWeb, :controller

  @spec home(term(), term()) :: term()
  def home(conn, _params) do
    render(conn, :home, layout: false)
  end
end
