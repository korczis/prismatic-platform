defmodule PrismaticHydraNexus.Supervision.CoordinationSupervisor do
  @moduledoc """
  Supervisor for coordination services.

  Manages the Conductor and EntityEmitter processes that bridge
  the Hydra pipeline with the Nexus entity store.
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
      {PrismaticHydraNexus.Coordination.Conductor, []},
      {PrismaticHydraNexus.Coordination.EntityEmitter, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
