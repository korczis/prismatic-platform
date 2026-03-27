# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticBrowserOrchestrator.Application do
  @moduledoc """
  OTP Application for the browser task orchestrator.

  Supervises the task registry, dynamic supervisor for task processes,
  and the approval gate GenServer.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      {Registry, keys: :unique, name: PrismaticBrowserOrchestrator.TaskRegistry},
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticBrowserOrchestrator.TaskSupervisor},
      PrismaticBrowserOrchestrator.ApprovalGate
    ]

    opts = [strategy: :one_for_one, name: PrismaticBrowserOrchestrator.Supervisor]

    Logger.debug("Starting PrismaticBrowserOrchestrator")
    Supervisor.start_link(children, opts)
  end
end
