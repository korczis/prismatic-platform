defmodule AppIde.Jobs.Supervisor do
  @moduledoc """
  Supervises all IDE job execution.

  Jobs are the core unit of work in AppIde. Instead of direct shell access,
  all operations (file reads, writes, command execution) are submitted as
  supervised jobs with configurable timeouts and audit trails.

  ## Supervision Strategy

  Uses `:one_for_one` strategy. Each job runs as an independent Task under
  `AppIde.Jobs.TaskSupervisor`. Failed jobs do not affect other running jobs.
  """

  use Supervisor

  @spec start_link(term()) :: Supervisor.on_start()
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, {Supervisor.sup_flags(), [Supervisor.child_spec()]}}
  def init(_opts) do
    children = [
      # Task supervisor for job execution with concurrency limits
      {Task.Supervisor, name: AppIde.Jobs.TaskSupervisor},

      # Job registry - tracks active and completed jobs
      {AppIde.Jobs.Registry, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
