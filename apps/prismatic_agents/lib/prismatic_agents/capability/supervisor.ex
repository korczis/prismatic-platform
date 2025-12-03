defmodule PrismaticAgents.Capability.Supervisor do
  @moduledoc """
  Supervisor for the capability discovery and routing system.

  Supervises:
  - Capability.Registry - ETS-backed agent capability storage
  - Capability.Router - Intelligent task routing

  Uses `:rest_for_one` strategy so that if the Registry crashes,
  the Router is also restarted (since it depends on Registry data).
  """

  use Supervisor

  require Logger

  @doc """
  Starts the capability system supervisor.
  """
  @impl true
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Registry must start first
      {PrismaticAgents.Capability.Registry, []},
      # Router depends on Registry
      {PrismaticAgents.Capability.Router, []}
    ]

    Logger.info("[CapabilitySupervisor] Starting capability system")

    Supervisor.init(children, strategy: :rest_for_one)
  end

  @doc """
  Returns the supervisor's child specifications.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 5000
    }
  end
end
