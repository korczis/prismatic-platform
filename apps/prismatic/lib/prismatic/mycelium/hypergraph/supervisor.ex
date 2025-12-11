defmodule Prismatic.Mycelium.Hypergraph.Supervisor do
  @moduledoc """
  Supervisor for the Mycelial Hypergraph Gen 2.0 subsystem.

  Manages hypergraph intelligence and temporal memory services
  as part of the TRANSCENDENT EVOLUTION Phase 1 foundation.

  ## Children

  1. **Engine** - Hypergraph intelligence engine
  2. **TemporalMemory** - Temporal pattern memory system

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if a child crashes, only that child restarts.
  """

  use Supervisor
  require Logger

  @doc """
  Start the Hypergraph supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Mycelium.Hypergraph.Engine, []},
      {Prismatic.Mycelium.Hypergraph.TemporalMemory, []}
    ]

    Logger.info("[Hypergraph.Supervisor] Starting Mycelial Hypergraph Gen 2.0 subsystem")

    Supervisor.init(children, strategy: :one_for_one)
  end
end
