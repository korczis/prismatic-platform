defmodule PrismaticStorageEcto.Application do
  @moduledoc """
  Application module for PrismaticStorageEcto.

  Starts the supervision tree for the Ecto storage adapter, including
  connection pool supervision and health monitoring.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Supervisor for adapter instances if needed
      # {PrismaticStorageEcto.AdapterSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorageEcto.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
