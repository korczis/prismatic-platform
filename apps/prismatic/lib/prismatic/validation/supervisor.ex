defmodule Prismatic.Validation.Supervisor do
  @moduledoc """
  Supervisor for the Validation system.

  Supervises the Orchestrator with :one_for_one strategy for automatic recovery.

  ## Supervision Tree

      Prismatic.Validation.Supervisor
      └── Prismatic.Validation.Orchestrator (permanent, GenServer)

  ## Restart Strategy

  - **Strategy**: `:one_for_one` - Only restart failed child
  - **Orchestrator**: `:permanent` - Always restart on failure
  - **Max restarts**: 3 within 5 seconds (default)

  ## Usage

      # Manual start (usually started by application supervisor)
      {:ok, pid} = Prismatic.Validation.Supervisor.start_link([])

      # Check health
      Prismatic.Validation.Orchestrator.health()
  """

  use Supervisor

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Validation Orchestrator - coordinates all validation adapters
      {Prismatic.Validation.Orchestrator, []}
    ]

    # :one_for_one - Independent failure isolation
    # If Orchestrator crashes, only it restarts
    Supervisor.init(children, strategy: :one_for_one)
  end
end
