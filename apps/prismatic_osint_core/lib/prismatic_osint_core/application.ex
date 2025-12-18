defmodule PrismaticOsintCore.Application do
  @moduledoc """
  OTP Application for PrismaticOsintCore.

  This application provides the core OSINT investigation infrastructure including:
  - Investigation orchestration and coordination
  - Rate limiting for external API calls
  - Source behaviour definitions
  - Finding schema management

  ## Supervision Tree

  ```
  PrismaticOsintCore.Supervisor
  └── Investigation.Supervisor
      ├── Registry (investigation_registry)
      ├── Registry (rate_limiter_registry)
      ├── DynamicSupervisor (investigation_dynamic)
      └── Task.Supervisor (investigation_tasks)
  ```
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # Investigation subsystem supervisor - manages investigation orchestration
      PrismaticOsintCore.Investigation.Supervisor
    ]

    Logger.info("Starting PrismaticOsintCore application with #{length(children)} children")

    opts = [strategy: :one_for_one, name: PrismaticOsintCore.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
