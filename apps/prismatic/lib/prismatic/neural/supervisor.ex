defmodule Prismatic.Neural.Supervisor do
  @moduledoc """
  Supervisor for the AXON Neural Intelligence subsystem.

  Manages the neural pattern recognition and quality prediction services
  as part of the TRANSCENDENT EVOLUTION Phase 1 foundation.

  ## Children

  1. **PatternEngine** - Neural pattern recognition and embedding
  2. **QualityProphet** - Quality violation prediction

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if a child crashes, only that child restarts.
  This allows independent operation of pattern and quality services.
  """

  use Supervisor
  require Logger

  @doc """
  Start the Neural Intelligence supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Neural.PatternEngine, []},
      {Prismatic.Neural.QualityProphet, []}
    ]

    Logger.info("[Neural.Supervisor] Starting AXON Neural Intelligence subsystem")

    Supervisor.init(children, strategy: :one_for_one)
  end
end
