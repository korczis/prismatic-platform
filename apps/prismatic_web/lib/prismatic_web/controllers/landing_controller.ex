defmodule PrismaticWeb.LandingController do
  @moduledoc """
  Simple landing page controller for UI_PREVIEW mode.
  No database, no Blackboard, just static HTML rendering.
  """

  use PrismaticWeb, :controller

  def index(conn, _params) do
    render(conn, :index)
  end
end
