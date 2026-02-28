defmodule PrismaticDark.Sandbox.Supervisor do
  @moduledoc """
  Supervisor for sandbox isolation monitoring in PrismaticDark.

  Manages all sandbox isolation processes including network, filesystem,
  process, and resource isolation monitoring.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Network isolation monitor
      {PrismaticDark.Sandbox.NetworkIsolation, []},

      # Filesystem isolation monitor
      {PrismaticDark.Sandbox.FilesystemIsolation, []},

      # Process isolation monitor
      {PrismaticDark.Sandbox.ProcessIsolation, []},

      # Resource usage monitor
      {PrismaticDark.Sandbox.ResourceMonitor, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
