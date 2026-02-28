defmodule PrismaticHydraNexus.Supervision.ResolutionSupervisor do
  @moduledoc """
  Supervisor for resolution pipeline services.

  Manages the lifecycle of Hydra-to-Nexus resolution processes including
  the dispatcher and subscriber.
  """

  use Supervisor

  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(keyword()) :: {:ok, {Supervisor.sup_flags(), [Supervisor.child_spec()]}}
  def init(_opts) do
    children = [
      {PrismaticHydraNexus.Resolution.Dispatcher, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
