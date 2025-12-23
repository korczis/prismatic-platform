defmodule PrismaticWeb.VisitorIntelligenceController do
  @moduledoc """
  Controller for Visitor Intelligence pages - HAWKEYE project.

  Stub implementation - full functionality to be implemented in Phase 3.
  """
  use PrismaticWeb, :controller

  def index(conn, _params) do
    render(conn, :index, page_title: "Visitor Intelligence")
  end

  def show(conn, %{"id" => _id}) do
    render(conn, :show, page_title: "Visitor Details")
  end
end
