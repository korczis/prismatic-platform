defmodule Prismatic.Blackboard.Supervisor do
  @moduledoc """
  Lightweight OTP wrapper for the Blackboard subsystem.

  The previous implementation supervised a GenServer-backed Blackboard at
  `Prismatic.Blackboard`; that module was removed in commit `d024f8be4c`
  ("finalize embeddings provider architecture and cleanup") and the
  Blackboard surface area has been reimplemented as a stateless facade
  (see `apps/prismatic/lib/prismatic/blackboard.ex`).

  This supervisor still exists for two reasons:
  1. Provide a single child spec to wire into `Prismatic.Application`.
  2. Initialize ETS tables when the configured store is the
     `Prismatic.Blackboard.Store.ETS` backend (test/dev convenience).
  3. Keep `Prismatic.Blackboard.TaskSupervisor` available for
     asynchronous conflict-detection / snapshot Tasks.
  """

  use Supervisor
  require Logger

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    case Prismatic.Blackboard.Store.impl() do
      Prismatic.Blackboard.Store.ETS ->
        Prismatic.Blackboard.Store.ETS.init_tables()

      _ ->
        :ok
    end

    maybe_attach_integrations()

    children = [
      {Task.Supervisor, name: Prismatic.Blackboard.TaskSupervisor}
    ]

    Logger.debug("Prismatic.Blackboard.Supervisor started (stateless facade)")
    Supervisor.init(children, strategy: :one_for_one)
  end

  defp maybe_attach_integrations do
    integrations = Application.get_env(:prismatic, :blackboard_integrations, [])

    if Keyword.get(integrations, :decision_pipeline, true) do
      Prismatic.Blackboard.Integrations.DecisionPipeline.attach()
    end

    if Keyword.get(integrations, :agent_runtime, true) do
      Prismatic.Blackboard.Integrations.AgentRuntime.attach()
    end

    :ok
  end
end
