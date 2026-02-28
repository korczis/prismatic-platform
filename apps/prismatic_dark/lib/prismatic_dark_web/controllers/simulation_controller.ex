defmodule PrismaticDarkWeb.SimulationController do
  @moduledoc """
  Controller for simulation API endpoints.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :controller

  def start(conn, _params) do
    json(conn, %{status: "simulation_started", message: "Educational simulation started"})
  end

  def show(conn, %{"id" => id}) do
    json(conn, %{id: id, status: "running", message: "Educational simulation status"})
  end

  def stop(conn, %{"id" => id}) do
    json(conn, %{id: id, status: "stopped", message: "Educational simulation stopped"})
  end
end
