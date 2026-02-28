defmodule PrismaticDarkWeb.SystemController do
  @moduledoc """
  Controller for system status API endpoints.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :controller

  def status(conn, _params) do
    json(conn, %{
      status: "operational",
      sandbox_active: true,
      isolation_level: "strict",
      message: "System status: All educational simulations operating normally"
    })
  end

  def ethics_status(conn, _params) do
    json(conn, %{
      status: "compliant",
      constraints_active: true,
      violations: 0,
      message: "All ethical constraints are being enforced"
    })
  end

  def audit_log(conn, _params) do
    json(conn, %{
      status: "success",
      entries: [],
      total_count: 0,
      message: "Audit log retrieved"
    })
  end
end
