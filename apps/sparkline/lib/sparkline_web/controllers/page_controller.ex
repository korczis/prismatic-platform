defmodule SparklineWeb.PageController do
  @moduledoc """
  Landing page and legacy home page controller (classic Phoenix, no LiveView).
  """
  use SparklineWeb, :controller

  def landing(conn, params) do
    show_overlay = Map.get(params, "overlay", "0") == "1"

    render(conn, :landing,
      page_title: "Verdict - Know before you post",
      show_overlay: show_overlay
    )
  end

  def landing_elegant(conn, _params) do
    render(conn, :landing_elegant,
      page_title: "Verdict - AI-Powered Content Intelligence",
      layout: false
    )
  end

  def home(conn, _params) do
    render(conn, :home)
  end
end
