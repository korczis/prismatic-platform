defmodule PrismaticNexus.Supervision.ResolutionSupervisor do
  @moduledoc """
  Supervisor for entity resolution services.

  Manages the lifecycle of resolution-related processes including
  the canonical store, temporal tracker, and resolution engine.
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
      {PrismaticNexus.Resolution.CanonicalStore, []},
      {PrismaticNexus.Resolution.Temporal, []},
      {PrismaticNexus.Resolution.Engine, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
