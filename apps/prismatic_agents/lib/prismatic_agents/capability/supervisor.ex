defmodule PrismaticAgents.Capability.Supervisor do
  @moduledoc """
  Supervisor for the Capability Discovery & Routing system.

  This supervisor manages the Agent Marketplace infrastructure, enabling:
  - Dynamic agent registration and discovery
  - Capability-based routing for task assignment
  - <1 hour setup time for new agent types

  ## Child Processes

  - `Capability.Registry` - Stores agent capabilities and metadata
  - `Capability.Router` - Routes tasks to capable agents
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Capability Supervisor.
  """
  @spec start_link(term()) :: Supervisor.on_start()
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    Logger.info("Starting Capability Discovery & Routing system...")

    children = [
      # Capability Registry - ETS-backed agent capability storage
      PrismaticAgents.Capability.Registry,
      # Capability Router - Routes tasks to capable agents
      PrismaticAgents.Capability.Router
    ]

    opts = [strategy: :one_for_one, name: __MODULE__]

    Supervisor.init(children, opts)
  end
end
