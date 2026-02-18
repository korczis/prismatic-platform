defmodule PrismaticNexus.Supervision.EntitySupervisor do
  @moduledoc """
  Supervisor for entity resolution services.

  Manages the lifecycle of entity-related processes including
  the ETS-backed entity store for in-memory entity caching.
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
      {PrismaticNexus.Entity.Store, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
