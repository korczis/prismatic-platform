defmodule PrismaticSecurity.Application do
  @moduledoc """
  The PrismaticSecurity Application.

  This application provides comprehensive IP leakage prevention and security
  monitoring for selective open source releases.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Core security services
      {PrismaticSecurity.AlertManager, []},
      {PrismaticSecurity.ComplianceReporter, []},

      # Continuous monitoring (started on demand)
      # {PrismaticSecurity.ContinuousValidator, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticSecurity.Supervisor]
    Supervisor.start_link(children, opts)
  end
end