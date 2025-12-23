defmodule PrismaticWeb.VisitorIntelligenceApiController do
  @moduledoc """
  API controller for Visitor Intelligence - HAWKEYE project.

  Stub implementation - full API to be implemented in Phase 3.
  """
  use PrismaticWeb, :controller

  def index(conn, _params) do
    json(conn, %{status: "ok", message: "HAWKEYE API coming soon"})
  end

  def show(conn, %{"id" => id}) do
    json(conn, %{status: "ok", id: id, message: "HAWKEYE API coming soon"})
  end

  def track(conn, _params) do
    json(conn, %{status: "ok", message: "Tracking endpoint coming soon"})
  end

  def enrich(conn, _params) do
    json(conn, %{status: "ok", message: "Enrichment endpoint coming soon"})
  end

  def analytics(conn, _params) do
    json(conn, %{status: "ok", message: "Analytics endpoint coming soon"})
  end

  def export(conn, _params) do
    json(conn, %{status: "ok", message: "Export endpoint coming soon"})
  end

  def stats(conn, _params) do
    json(conn, %{status: "ok", message: "Stats endpoint coming soon"})
  end
end
