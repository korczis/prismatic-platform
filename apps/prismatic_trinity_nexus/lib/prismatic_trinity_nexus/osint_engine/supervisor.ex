defmodule PrismaticTrinityNexus.OSINTEngine.Supervisor do
  @moduledoc """
  Supervision tree for the OSINT Engine subsystem.

  Manages:
  - Main OSINT Engine GenServer
  - Source worker supervision
  - Rate limiting coordination
  - Result aggregation processes
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Main OSINT Engine coordinator
      PrismaticTrinityNexus.OSINTEngine,

      # Source worker dynamic supervisor
      {DynamicSupervisor, strategy: :one_for_one, name: OSINTEngine.SourceWorkerSupervisor},

      # Rate limiting coordinator
      PrismaticTrinityNexus.OSINTEngine.RateLimiter,

      # Result aggregator
      PrismaticTrinityNexus.OSINTEngine.ResultAggregator,

      # Source registry for tracking active sources
      {Registry, keys: :unique, name: OSINTEngine.SourceRegistry}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
