defmodule Prismatic.Blackboard.Supervisor do
  @moduledoc """
  Supervision tree for Blackboard system with ADR-0010 persistence infrastructure.

  Manages:
  - Blackboard GenServer (core blackboard operations)
  - TaskSupervisor (async persistence operations)

  This supervision strategy ensures that persistence operations can fail
  independently without crashing the main blackboard process.

  ## Supervision Strategy

  Uses `:one_for_one` strategy:
  - If TaskSupervisor crashes, only async persistence is affected
  - If Blackboard crashes, it restarts with fresh ETS tables
  - Both processes restart independently

  ## Usage

      # In application.ex supervision tree
      Prismatic.Blackboard.Supervisor

  """

  use Supervisor
  require Logger

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      # Task.Supervisor for async persistence operations
      {Task.Supervisor, name: Prismatic.Blackboard.TaskSupervisor},

      # Main Blackboard GenServer
      {Prismatic.Blackboard, opts}
    ]

    Logger.info("Starting Blackboard supervision tree with persistence support")

    Supervisor.init(children, strategy: :one_for_one)
  end
end
