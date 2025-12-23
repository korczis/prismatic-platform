defmodule PrismaticWeb.API.VisitorsController do
  @moduledoc """
  REST API controller for visitors - HAWKEYE project.

  Stub implementation - full API to be implemented in Phase 3.
  """
  use PrismaticWeb, :controller

  def index(conn, _params) do
    json(conn, %{status: "ok", visitors: [], message: "HAWKEYE API coming soon"})
  end

  def show(conn, %{"id" => id}) do
    json(conn, %{status: "ok", id: id, visitor: nil, message: "HAWKEYE API coming soon"})
  end
end
