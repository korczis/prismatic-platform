defmodule PrismaticPerimeterWeb.Sandbox.Supervisor do
  @moduledoc """
  Supervisor for sandbox isolation components.

  Manages the lifecycle of:
  - AuditLogger GenServer (must start first for audit logging)
  - NetworkIsolation GenServer
  - ResourceMonitor GenServer

  Uses :rest_for_one strategy - AuditLogger must be available
  before NetworkIsolation and ResourceMonitor start, as they
  depend on it for audit logging.
  """

  use Supervisor

  @doc "Starts the sandbox supervisor"
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      # AuditLogger must start first - other components depend on it
      {PrismaticPerimeterWeb.Sandbox.AuditLogger, opts},
      {PrismaticPerimeterWeb.Sandbox.NetworkIsolation, opts},
      {PrismaticPerimeterWeb.Sandbox.ResourceMonitor, opts}
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
