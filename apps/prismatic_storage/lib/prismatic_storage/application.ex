defmodule PrismaticStorage.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    # Get libcluster topology configuration
    topologies = Application.get_env(:libcluster, :topologies, [])

    children = [
      # 1. Cluster topology management (libcluster)
      # Automatically discovers and connects nodes in the cluster
      {Cluster.Supervisor, [topologies, [name: PrismaticStorage.ClusterSupervisor]]},

      # 2. Distributed registry (Horde.Registry)
      # Cluster-wide adapter registration using CRDTs
      {PrismaticStorage.DistributedRegistry, []},

      # 3. Distributed supervisor (Horde.DynamicSupervisor)
      # Cluster-wide process distribution and supervision
      {PrismaticStorage.DistributedSupervisor, []},

      # 4. Legacy components (for backwards compatibility)
      # Built-in Registry for storing adapters (renamed to avoid conflict with our GenServer)
      {Registry, keys: :unique, name: PrismaticStorage.AdapterRegistry},
      # Our custom registry GenServer (will be deprecated in favor of DistributedRegistry)
      PrismaticStorage.Registry
    ]

    # Attach telemetry handlers
    PrismaticStorage.Telemetry.attach_default_handlers()

    # Log cluster node information
    Logger.info("Starting Prismatic Storage on node: #{node()}")
    Logger.info("Libcluster topologies: #{inspect(Keyword.keys(topologies))}")

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticStorage.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
