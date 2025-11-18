defmodule Prismatic.TacticalOps.Supervisor do
  @moduledoc """
  Supervision tree for Tactical Operations Commander.

  Supervises the Commander GenServer and Task.Supervisor for concurrent operations.

  ## Architecture

  ```
  Prismatic.TacticalOps.Supervisor (one_for_one)
  ├── Task.Supervisor (TaskSupervisor) - Concurrent operation execution
  └── Prismatic.TacticalOps.Commander (GenServer) - Operation coordination
  ```

  ## Usage

      # Started automatically by Prismatic.Application
      # Or start manually:
      {:ok, pid} = Prismatic.TacticalOps.Supervisor.start_link([])
  """

  use Supervisor
  require Logger

  @doc """
  Starts the Tactical Operations Supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Task.Supervisor for concurrent operation execution
      {Task.Supervisor, name: Prismatic.TacticalOps.TaskSupervisor},

      # Commander GenServer for operation coordination
      Prismatic.TacticalOps.Commander
    ]

    Logger.info("[TacticalOps.Supervisor] Starting with Task.Supervisor and Commander")

    # one_for_one: If Commander crashes, TaskSupervisor stays running
    # If TaskSupervisor crashes, Commander restarts and re-discovers it
    Supervisor.init(children, strategy: :one_for_one)
  end
end
