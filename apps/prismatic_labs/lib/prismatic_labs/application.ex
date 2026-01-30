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

  @doc """
  Returns a child spec for starting the application under a supervisor.

  This is used by tests and external supervisors that want to manage the
  PrismaticLabs application lifecycle.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start, [:normal, opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: :infinity
    }
  end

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
