defmodule PrismaticHydra.Supervision.PipelineSupervisor do
  @moduledoc """
  Supervisor for the continuous intelligence pipeline.

  Manages the adapter registry and scheduling components.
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
      {PrismaticHydra.Bridge.AdapterRegistry, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
