defmodule PrismaticLabs.Application do
  @moduledoc """
  OTP Application for Prismatic Labs - Sandboxed Development Environment.

  Provides:
  - Process isolation and resource monitoring
  - Session lifecycle management
  - Sandbox execution coordination
  - Telemetry and audit integration
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for sandbox processes
      {Registry, keys: :unique, name: PrismaticLabs.SandboxRegistry},

      # Core GenServers
      PrismaticLabs.SandboxManager,
      PrismaticLabs.ResourceMonitor,
      PrismaticLabs.SessionManager,

      # Dynamic supervisor for worker processes
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticLabs.ProcessPool},

      # Telemetry and monitoring
      PrismaticLabs.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticLabs.Supervisor]
    Supervisor.start_link(children, opts)
  end
end