defmodule PrismaticStorageKuzudb.Application do
  @moduledoc """
  Application module for PrismaticStorageKuzudb.

  Starts the supervision tree for the KuzuDB storage adapter, including
  connection pool supervision, health monitoring, and graph database setup.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {PrismaticStorageKuzudb.ConnectionPool, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorageKuzudb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
