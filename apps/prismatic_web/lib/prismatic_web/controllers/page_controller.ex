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
end
