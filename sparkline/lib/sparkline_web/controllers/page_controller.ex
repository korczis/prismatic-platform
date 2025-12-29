defmodule SparklineWeb.PageController do
  use SparklineWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
