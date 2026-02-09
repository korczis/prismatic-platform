defmodule PrismaticStorageRedis.Application do
  @moduledoc """
  Application module for PrismaticStorageRedis.

  Starts the supervision tree for the Redis storage adapter, including
  connection pool supervision, health monitoring, and pub/sub support.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {PrismaticStorageRedis.ConnectionPool, []}
    ]

    opts = [
      strategy: :one_for_one,
      name: PrismaticStorageRedis.Supervisor,
      max_restarts: 5,
      max_seconds: 60
    ]

    Supervisor.start_link(children, opts)
  end
end
