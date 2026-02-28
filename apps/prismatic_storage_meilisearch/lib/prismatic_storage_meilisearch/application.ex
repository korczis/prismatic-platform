defmodule PrismaticStorageMeilisearch.Application do
  @moduledoc """
  Application module for PrismaticStorageMeilisearch.

  Starts the supervision tree for the Meilisearch storage adapter, including
  HTTP client supervision and health monitoring.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Supervisor for adapter instances if needed
      # {PrismaticStorageMeilisearch.AdapterSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorageMeilisearch.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
