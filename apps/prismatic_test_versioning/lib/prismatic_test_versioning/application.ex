defmodule PrismaticTestVersioning.Application do
  @moduledoc """
  Application supervisor for PrismaticTestVersioning.

  Starts:
  - ETS-backed cache for loaded fixtures
  - Enforcement tracker GenServer
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticTestVersioning.Cache,
      PrismaticTestVersioning.Enforcement.Tracker
    ]

    opts = [strategy: :one_for_one, name: PrismaticTestVersioning.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
