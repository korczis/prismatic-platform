defmodule PrismaticStorage.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    # Get libcluster topology configuration
    topologies = Application.get_env(:libcluster, :topologies, [])

    children = [
      # 1. Cluster topology management (libcluster) - ENHANCED with 3NL integration
      {Cluster.Supervisor, [topologies, [name: PrismaticStorage.ClusterSupervisor]]},

      # 2. Distributed registry (Horde.Registry) - 3NL-ENHANCED distributed coordination
      {PrismaticStorage.DistributedRegistry, []},

      # 3. Distributed supervisor (Horde.DynamicSupervisor) - 3NL-ENHANCED supervision
      {PrismaticStorage.DistributedSupervisor, []},

      # 4. 3NL Distributed Coordinator - REVOLUTIONARY distributed intelligence
      {PrismaticStorage.Distributed.ThreeNLCoordinator, []},

      # 5. Legacy components (for backwards compatibility during transition)
      # Built-in Registry for storing adapters (renamed to avoid conflict with our GenServer)
      {Registry, keys: :unique, name: PrismaticStorage.AdapterRegistry},
      # Our custom registry GenServer (will be deprecated in favor of DistributedRegistry)
      PrismaticStorage.Registry,

      # 6. FallbackCoordinator - Manages adapter availability and fallback routing
      # Must start after Registry but before adapters use it
      PrismaticStorage.FallbackCoordinator

      # Note: MetricsCollector is managed by Prismatic.Storage.Supervisor for proper coordination
    ]

    # Attach telemetry handlers
    PrismaticStorage.Telemetry.attach_default_handlers()

    # Install circuit breakers for external services
    install_circuit_breakers()

    # Log cluster node information
    Logger.info("Starting Prismatic Storage on node: #{node()}")
    Logger.info("Libcluster topologies: #{inspect(Keyword.keys(topologies))}")

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticStorage.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Private functions

  defp install_circuit_breakers do
    # Install circuit breakers for external services
    PrismaticStorage.CircuitBreaker.install(:meilisearch,
      failure_threshold: 5,
      failure_window: 60_000,
      reset_timeout: 30_000
    )

    PrismaticStorage.CircuitBreaker.install(:kuzudb,
      failure_threshold: 5,
      failure_window: 60_000,
      reset_timeout: 30_000
    )

    PrismaticStorage.CircuitBreaker.install(:external_api,
      failure_threshold: 3,
      failure_window: 30_000,
      reset_timeout: 60_000
    )

    Logger.info("Circuit breakers installed: [:meilisearch, :kuzudb, :external_api]")
  end
end
