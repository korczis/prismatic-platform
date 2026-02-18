defmodule PrismaticHydra.Supervision.PipelineSupervisor do
  @moduledoc """
  Supervisor for the continuous intelligence pipeline.

  Manages the adapter registry, change detection, flow control,
  dead letter queue, and Broadway pipeline processes.

  ## Supervision Tree

      PipelineSupervisor (one_for_one)
      +-- AdapterRegistry (GenServer + ETS)
      +-- Change.Detector (GenServer + ETS)
      +-- Flow.Backpressure (GenServer)
      +-- Flow.DeadLetter (GenServer + ETS)
      +-- Phoenix.PubSub (PrismaticHydra.PubSub)

  Broadway pipelines are started on-demand via `start_pipeline/1`
  rather than at boot, since they require the support infrastructure
  to be available first.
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
      {Phoenix.PubSub, name: PrismaticHydra.PubSub},
      {PrismaticHydra.Bridge.AdapterRegistry, []},
      {PrismaticHydra.Change.Detector, []},
      {PrismaticHydra.Flow.Backpressure, []},
      {PrismaticHydra.Flow.DeadLetter, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
